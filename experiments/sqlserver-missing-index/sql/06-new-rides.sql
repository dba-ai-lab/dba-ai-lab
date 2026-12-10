/* SQL Server AI Lab - 500 new rides arrive one by one (app inserts). Run with -Var "START=2026-11-28 06:00". */
SET NOCOUNT ON;
USE BikeShareLab;
DECLARE @i int = 0;
WHILE @i < 500
BEGIN
    INSERT dbo.Rides (BikeId, StartStation, EndStation, StartedAt, DurationMin, RiderType, FareEur)
    VALUES (1 + (@i * 13) % 400, 1 + (@i * 5) % 24, 1 + (@i * 7) % 24,
            DATEADD(second, @i * 61, '$(START)'), 4 + @i % 40,
            CASE WHEN @i % 3 = 0 THEN 'casual' ELSE 'member' END, CAST(1.48 + (@i % 40) * 0.12 AS decimal(6,2)));
    SET @i += 1;
END;
GO
