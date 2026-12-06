USE PharmaRx; SET NOCOUNT ON;
PRINT '== A4 covering index (DROP_EXISTING, ONLINE)';
SET STATISTICS TIME ON;
CREATE INDEX IX_Rx_Pharmacy_FilledAt ON dbo.Prescriptions (PharmacyID, FilledAt)
  INCLUDE (PatientRef, DrugCode, Qty, Notes) WITH (DROP_EXISTING = ON, ONLINE = ON);
SET STATISTICS TIME OFF;
DBCC FREEPROCCACHE WITH NO_INFOMSGS;
EXEC dbo.GetPharmacyFills 517, '2026-11-01';
SET STATISTICS IO, TIME ON;
PRINT '== A4 hospital pharmacy after small one (cached plan)';
EXEC dbo.GetPharmacyFills 1, '2026-11-01';
SET STATISTICS IO, TIME OFF;
EXEC sp_spaceused 'dbo.Prescriptions';
