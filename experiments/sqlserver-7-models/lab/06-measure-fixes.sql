USE PharmaRx;
SET NOCOUNT ON;
GO
CREATE OR ALTER PROCEDURE dbo.Fills_Recompile @PharmacyID int, @Since datetime2(0) AS
SELECT p.PrescriptionID, p.PatientRef, p.DrugCode, p.FilledAt, p.Qty, p.Notes FROM dbo.Prescriptions p
WHERE p.PharmacyID = @PharmacyID AND p.FilledAt >= @Since ORDER BY p.FilledAt DESC OPTION (RECOMPILE);
GO
CREATE OR ALTER PROCEDURE dbo.Fills_Unknown @PharmacyID int, @Since datetime2(0) AS
SELECT p.PrescriptionID, p.PatientRef, p.DrugCode, p.FilledAt, p.Qty, p.Notes FROM dbo.Prescriptions p
WHERE p.PharmacyID = @PharmacyID AND p.FilledAt >= @Since ORDER BY p.FilledAt DESC OPTION (OPTIMIZE FOR UNKNOWN);
GO
CREATE OR ALTER PROCEDURE dbo.PatientRx_Varchar @PatientRef varchar(20) AS
SELECT PrescriptionID, PharmacyID, DrugCode, FilledAt, Status FROM dbo.Prescriptions WHERE PatientRef = @PatientRef;
GO
PRINT '== A1 OPTION (RECOMPILE), hospital pharmacy';
SET STATISTICS IO, TIME ON;
EXEC dbo.Fills_Recompile 1, '2026-11-01';
PRINT '== A1b OPTION (RECOMPILE), small pharmacy';
EXEC dbo.Fills_Recompile 517, '2026-11-01';
PRINT '== A2 OPTIMIZE FOR UNKNOWN, hospital pharmacy';
EXEC dbo.Fills_Unknown 1, '2026-11-01';
PRINT '== B1 varchar parameter';
EXEC dbo.PatientRx_Varchar 'PT-0012345';
SET STATISTICS IO, TIME OFF;
GO
PRINT '== A3 compatibility level 160 (PSP), small first then hospital';
ALTER DATABASE PharmaRx SET COMPATIBILITY_LEVEL = 160;
GO
USE PharmaRx;
DBCC FREEPROCCACHE WITH NO_INFOMSGS;
EXEC dbo.GetPharmacyFills 517, '2026-11-01';
SET STATISTICS IO, TIME ON;
EXEC dbo.GetPharmacyFills 1, '2026-11-01';
SET STATISTICS IO, TIME OFF;
GO
ALTER DATABASE PharmaRx SET COMPATIBILITY_LEVEL = 150;
GO
