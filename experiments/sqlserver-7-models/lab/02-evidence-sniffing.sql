USE PharmaRx;
DBCC FREEPROCCACHE WITH NO_INFOMSGS;
SET NOCOUNT ON;
-- 08:55 a small pharmacy opens the portal first: its plan gets cached
EXEC dbo.GetPharmacyFills @PharmacyID = 517, @Since = '2026-11-01';
-- 09:02 the central hospital pharmacy runs the same report
SET STATISTICS IO, TIME ON;
SET STATISTICS XML ON;
EXEC dbo.GetPharmacyFills @PharmacyID = 1, @Since = '2026-11-01';
SET STATISTICS XML OFF;
SET STATISTICS IO, TIME OFF;
