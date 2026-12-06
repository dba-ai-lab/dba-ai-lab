## 1. `dbo.GetPharmacyFills` — hastane raporu

**Kök neden ve kanıt.** Prosedür, 08:55’te eczane 517 için derlenen planı hastane için yeniden kullanıyor. Gerçek planda `@PharmacyID` derleme değeri `517`, çalışma değeri `1`. `@Since` iki çalıştırmada da aynı. Plan 106,79 satır tahmin ederken 98.010 satır buluyor ve her satır için bir Key Lookup yapıyor. Sonuç 300.411 mantıksal okuma ve 1.934 ms süre.

**Düzeltme.** Rapor sorgusunu her çağrının kendi parametreleriyle derletirim.

```sql
CREATE OR ALTER PROCEDURE dbo.GetPharmacyFills
    @PharmacyID int,
    @Since datetime2(0)
AS
SELECT p.PrescriptionID, p.PatientRef, p.DrugCode,
       p.FilledAt, p.Qty, p.Notes
FROM dbo.Prescriptions AS p
WHERE p.PharmacyID = @PharmacyID
  AND p.FilledAt >= @Since
ORDER BY p.FilledAt DESC
OPTION (RECOMPILE);
GO
```

**Doğrulama.** `2026-11-01` için 517 ve 1’i iki farklı sırada, gerçek plan ve `SET STATISTICS IO, TIME ON` ile çalıştırırım. Her planın kendi parametreleriyle derlendiğini, sonuçların aynı kaldığını ve hastane çağrısında lookup sayısı, mantıksal okuma ve sürenin başlangıç ölçümüne göre nasıl değiştiğini kontrol ederim. Küçük eczane çağrısında yeniden derlemenin toplam süreye etkisini de ölçerim.

## 2. `dbo.GetPatientRx` — hasta araması

**Kök neden ve kanıt.** `nvarchar(20)` parametresi, `varchar(20)` olan `PatientRef` sütununun karşılaştırma sırasında dönüştürülmesine yol açıyor. Plandaki `ConvertIssue="Seek Plan"` uyarısı dönüşümün sütun üzerinde olduğunu açıkça gösteriyor. `IX_Rx_PatientRef` taraması tek sonuç için 3.582 mantıksal okuma yapıyor ve çağrı 449 ms sürüyor.

**Düzeltme.** Prosedür parametresini sütunla aynı tipe getiririm. .NET çağrısında da parametreyi `SqlDbType.VarChar`, boyutu `20` olarak bağlarım.

```sql
CREATE OR ALTER PROCEDURE dbo.GetPatientRx
    @PatientRef varchar(20)
AS
SELECT PrescriptionID, PharmacyID, DrugCode, FilledAt, Status
FROM dbo.Prescriptions
WHERE PatientRef = @PatientRef;
GO
```

**Doğrulama.** `PT-0012345` için aynı satırın geldiğini, gerçek planda `IX_Rx_PatientRef` üzerinde eşitlik seek’i kullanıldığını ve sütun dönüşümü uyarısının kalktığını kontrol ederim. Mantıksal okumaları ve süreyi önceki ölçümle karşılaştırırım. Uygulama çağrısını da yeni bağlama tipiyle sınarım.

## 3. `dbo.FillRx` ve `dbo.CancelRx` — gece batch’i

**Kök neden ve kanıt.** Deadlock grafiğinde SPID 52 (`FillRx`) `PK_Inventory` üzerinde X kilidi tutup reçete anahtarını bekliyor. SPID 56 (`CancelRx`) reçete anahtarında X kilidi tutup aynı envanter anahtarını bekliyor. Grafik SPID 56’yı kurban olarak gösteriyor. `WAITFOR` kilitlerin tutulduğu süreyi uzatıyor.

1205 kurban işlemini geri alır. Sonraki 3930 hataları ve batch sonundaki 3998, daha sonra commit edilemeyen bir işlem bulunduğunu gösteriyor. Yalnızca hata yazdıran `CATCH` açık işlemi temizlemiyor. Grafikte iki oturumda da `trancount="2"` var. Verilen kod bu ek işlem seviyesinin kaynağını veya sonraki işlemi hangi hatanın commit edilemez duruma getirdiğini belirlemeye yetmiyor.

**Düzeltme.** İki prosedür de önce envanteri, sonra reçeteyi günceller. Gece batch’i her çağrıya açık işlem olmadan girer ve oturum başında `SET IMPLICIT_TRANSACTIONS OFF;` çalıştırır. Bu kullanımda prosedürler işlemin tamamından sorumludur.

```sql
CREATE OR ALTER PROCEDURE dbo.FillRx
    @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Inventory
    SET OnHand = OnHand - 1
    WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;

    UPDATE dbo.Prescriptions
    SET Status = 'F'
    WHERE PrescriptionID = @PrescriptionID;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

CREATE OR ALTER PROCEDURE dbo.CancelRx
    @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Inventory
    SET OnHand = OnHand + 1
    WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;

    UPDATE dbo.Prescriptions
    SET Status = 'C'
    WHERE PrescriptionID = @PrescriptionID;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
```

**Doğrulama.** Test ortamında aynı anahtarlarla iki eşzamanlı 30 çağrılık döngüyü tekrarlayıp 1205, 3930, 3998 ve `system_health` kayıtlarını kontrol ederim. Ayrıca ikinci `UPDATE` sırasında kontrollü bir hata oluşturup ilk güncellemenin geri alındığını, çağıran `CATCH` içinde `XACT_STATE()` ve `@@TRANCOUNT` değerlerinin `0` olduğunu ve aynı oturumdaki sonraki geçerli çağrının başarılı olduğunu doğrularım.