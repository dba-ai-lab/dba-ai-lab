USE PharmaRx; SET NOCOUNT ON;
DECLARE @i int = 0;
WHILE @i < 30 BEGIN
  BEGIN TRY EXEC dbo.CancelRx @PrescriptionID = 4004, @PharmacyID = 1, @DrugCode = 'AMX500'; END TRY
  BEGIN CATCH PRINT CONCAT('CancelRx: error ', ERROR_NUMBER(), ' ', LEFT(ERROR_MESSAGE(), 90)); END CATCH
  SET @i += 1;
END
