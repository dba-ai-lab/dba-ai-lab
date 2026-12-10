/* SQL Server AI Lab - one simulated day of BikeShare app traffic (parameterized, like a real app).
   W1 ops dashboard:   rides + revenue per station in a time window   (every 5 minutes)
   W2 marketing report: casual riders per day for a date range          (a few times a day)
   W3 support screen:  last 20 rides of one bike, SELECT *              (on every support call)
   W4 workshop screen: open tickets of one bike                         (small table)
   W5 analyst:         one ad-hoc question, run once                    */
SET NOCOUNT ON;
USE BikeShareLab;
DECLARE @i int, @from datetime2(0), @to datetime2(0), @bike int;
DECLARE @w1 nvarchar(max) = N'SELECT StartStation, COUNT(*) AS Rides, SUM(FareEur) AS RevenueEur
FROM dbo.Rides WHERE StartedAt >= @from AND StartedAt < @to GROUP BY StartStation;';
DECLARE @w2 nvarchar(max) = N'SELECT CAST(StartedAt AS date) AS RideDate, COUNT(*) AS Rides, AVG(DurationMin) AS AvgMin
FROM dbo.Rides WHERE RiderType = @type AND StartedAt >= @from AND StartedAt < @to
GROUP BY CAST(StartedAt AS date);';
DECLARE @w3 nvarchar(max) = N'SELECT TOP (20) * FROM dbo.Rides WHERE BikeId = @bike ORDER BY StartedAt DESC;';
DECLARE @w4 nvarchar(max) = N'SELECT MaintenanceId, OpenedAt, Issue FROM dbo.Maintenance WHERE BikeId = @bike AND ClosedAt IS NULL;';

-- W1: 288 dashboard refreshes, last-60-minutes window sliding through 2026-11-27
SET @i = 0;
WHILE @i < 288
BEGIN
    SET @to = DATEADD(minute, 5 * (@i + 1), '2026-11-27');
    SET @from = DATEADD(minute, -60, @to);
    EXEC sp_executesql @w1, N'@from datetime2(0), @to datetime2(0)', @from, @to;
    SET @i += 1;
END;
-- W2: 12 report runs, 7-day windows
SET @i = 0;
WHILE @i < 12
BEGIN
    SET @from = DATEADD(day, 7 * @i, '2026-09-01'); SET @to = DATEADD(day, 7, @from);
    EXEC sp_executesql @w2, N'@type varchar(10), @from datetime2(0), @to datetime2(0)', 'casual', @from, @to;
    SET @i += 1;
END;
-- W3: 600 support lookups
SET @i = 0;
WHILE @i < 600
BEGIN
    SET @bike = 1 + (@i * 37) % 400;
    EXEC sp_executesql @w3, N'@bike int', @bike;
    SET @i += 1;
END;
-- W4: 150 workshop lookups
SET @i = 0;
WHILE @i < 150
BEGIN
    SET @bike = 1 + (@i * 11) % 400;
    EXEC sp_executesql @w4, N'@bike int', @bike;
    SET @i += 1;
END;
-- W5: one ad-hoc analyst query
SELECT EndStation, COUNT(*) AS LongRides FROM dbo.Rides WHERE DurationMin >= 55 AND FareEur >= 7.00 GROUP BY EndStation;
GO
