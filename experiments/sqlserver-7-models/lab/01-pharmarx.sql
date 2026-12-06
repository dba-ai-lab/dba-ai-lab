-- PharmaRx: pharmacy prescription fills. Migrated from SQL Server 2019 (compatibility level 150).
CREATE DATABASE PharmaRx;
GO
ALTER DATABASE PharmaRx SET COMPATIBILITY_LEVEL = 150;
ALTER DATABASE PharmaRx SET RECOVERY SIMPLE;
GO
USE PharmaRx;
GO
CREATE TABLE dbo.Pharmacies (PharmacyID int PRIMARY KEY, Name varchar(60) NOT NULL, City varchar(40) NOT NULL);
CREATE TABLE dbo.Inventory (PharmacyID int NOT NULL, DrugCode varchar(12) NOT NULL, OnHand int NOT NULL,
  CONSTRAINT PK_Inventory PRIMARY KEY (PharmacyID, DrugCode));
CREATE TABLE dbo.Prescriptions (
  PrescriptionID int IDENTITY PRIMARY KEY,
  PharmacyID int NOT NULL,
  PatientRef varchar(20) NOT NULL,
  DrugCode varchar(12) NOT NULL,
  FilledAt datetime2(0) NOT NULL,
  Qty int NOT NULL,
  Status char(1) NOT NULL,          -- F filled, C cancelled, P pending
  Notes varchar(200) NULL);
GO
-- 1,000 pharmacies; pharmacy 1 is the central hospital pharmacy (most of the rows)
INSERT dbo.Pharmacies SELECT n, CONCAT('Pharmacy ', n), CASE n % 5 WHEN 0 THEN 'Lisbon' WHEN 1 THEN 'Lyon' WHEN 2 THEN 'Madrid' WHEN 3 THEN 'Izmir' ELSE 'Austin' END
FROM (SELECT TOP (1000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) n FROM sys.all_objects a CROSS JOIN sys.all_objects b) t;
INSERT dbo.Inventory SELECT p.PharmacyID, d.DrugCode, 500
FROM dbo.Pharmacies p CROSS JOIN (VALUES ('AMX500'),('IBU400'),('MET850'),('ATV20'),('OMP20')) d(DrugCode);
;WITH n AS (SELECT TOP (1200000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) i FROM sys.all_objects a CROSS JOIN sys.all_objects b CROSS JOIN sys.all_objects c)
INSERT dbo.Prescriptions (PharmacyID, PatientRef, DrugCode, FilledAt, Qty, Status, Notes)
SELECT CASE WHEN i % 4 <> 0 THEN 1 ELSE 2 + (i % 999) END,
       CONCAT('PT-', RIGHT(CONCAT('0000000', (i * 7919) % 2500000), 7)),
       CHOOSE(1 + i % 5, 'AMX500','IBU400','MET850','ATV20','OMP20'),
       DATEADD(minute, -(i % 525600), '2026-12-01T06:00:00'),
       1 + i % 3, CASE WHEN i % 50 = 0 THEN 'C' ELSE 'F' END, REPLICATE('x', 40)
FROM n;
GO
CREATE INDEX IX_Rx_Pharmacy_FilledAt ON dbo.Prescriptions (PharmacyID, FilledAt);
CREATE INDEX IX_Rx_PatientRef ON dbo.Prescriptions (PatientRef);
GO
-- report used by the pharmacy portal
CREATE OR ALTER PROCEDURE dbo.GetPharmacyFills @PharmacyID int, @Since datetime2(0)
AS
SELECT p.PrescriptionID, p.PatientRef, p.DrugCode, p.FilledAt, p.Qty, p.Notes
FROM dbo.Prescriptions p
WHERE p.PharmacyID = @PharmacyID AND p.FilledAt >= @Since
ORDER BY p.FilledAt DESC;
GO
-- patient lookup used by the call center (the app sends .NET strings)
CREATE OR ALTER PROCEDURE dbo.GetPatientRx @PatientRef nvarchar(20)
AS
SELECT PrescriptionID, PharmacyID, DrugCode, FilledAt, Status
FROM dbo.Prescriptions
WHERE PatientRef = @PatientRef;
GO
-- night batch: fill and cancel run at the same time
CREATE OR ALTER PROCEDURE dbo.FillRx @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
SET NOCOUNT ON;
BEGIN TRAN;
  UPDATE dbo.Inventory SET OnHand = OnHand - 1 WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
  WAITFOR DELAY '00:00:00.050';
  UPDATE dbo.Prescriptions SET Status = 'F' WHERE PrescriptionID = @PrescriptionID;
COMMIT;
GO
CREATE OR ALTER PROCEDURE dbo.CancelRx @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
SET NOCOUNT ON;
BEGIN TRAN;
  UPDATE dbo.Prescriptions SET Status = 'C' WHERE PrescriptionID = @PrescriptionID;
  WAITFOR DELAY '00:00:00.050';
  UPDATE dbo.Inventory SET OnHand = OnHand + 1 WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
COMMIT;
GO
