/* SQL Server AI Lab - measure the three app queries (logical reads + CPU/elapsed). Run before and after indexing. */
SET NOCOUNT ON;
USE BikeShareLab;
DECLARE @w1 nvarchar(max) = N'SELECT StartStation, COUNT(*) AS Rides, SUM(FareEur) AS RevenueEur
FROM dbo.Rides WHERE StartedAt >= @from AND StartedAt < @to GROUP BY StartStation;';
DECLARE @w2 nvarchar(max) = N'SELECT CAST(StartedAt AS date) AS RideDate, COUNT(*) AS Rides, AVG(DurationMin) AS AvgMin
FROM dbo.Rides WHERE RiderType = @type AND StartedAt >= @from AND StartedAt < @to
GROUP BY CAST(StartedAt AS date);';
DECLARE @w3 nvarchar(max) = N'SELECT TOP (20) * FROM dbo.Rides WHERE BikeId = @bike ORDER BY StartedAt DESC;';
SET STATISTICS IO, TIME ON;
PRINT '--- W1 ops dashboard';
EXEC sp_executesql @w1, N'@from datetime2(0), @to datetime2(0)', '2026-11-27 17:00', '2026-11-27 18:00';
PRINT '--- W2 marketing report';
EXEC sp_executesql @w2, N'@type varchar(10), @from datetime2(0), @to datetime2(0)', 'casual', '2026-11-01', '2026-11-08';
PRINT '--- W3 support screen';
EXEC sp_executesql @w3, N'@bike int', 117;
SET STATISTICS IO, TIME OFF;
GO
