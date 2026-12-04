/* SQL Server AI Lab - sample database for AI / MCP tests.
   City bike-share: stations, bikes, rides, maintenance.
   Run with sqlcmd -v APP_PASSWORD="..." (creates a least-privilege login for the MCP server). */
SET NOCOUNT ON;
IF DB_ID('BikeShareLab') IS NOT NULL
BEGIN
    ALTER DATABASE BikeShareLab SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE BikeShareLab;
END
GO
CREATE DATABASE BikeShareLab;
GO
ALTER DATABASE BikeShareLab SET QUERY_STORE = ON;
GO
USE BikeShareLab;
GO
CREATE TABLE dbo.Stations (
    StationId   int          NOT NULL PRIMARY KEY,
    StationName nvarchar(80) NOT NULL,
    District    nvarchar(40) NOT NULL,
    Docks       smallint     NOT NULL,
    OpenedOn    date         NOT NULL
);
CREATE TABLE dbo.Bikes (
    BikeId      int          NOT NULL PRIMARY KEY,
    Model       nvarchar(30) NOT NULL,
    IsElectric  bit          NOT NULL,
    InServiceOn date         NOT NULL,
    Status      varchar(12)  NOT NULL   -- active / repair / retired
);
CREATE TABLE dbo.Rides (
    RideId        bigint IDENTITY(1,1) NOT NULL PRIMARY KEY,
    BikeId        int          NOT NULL REFERENCES dbo.Bikes(BikeId),
    StartStation  int          NOT NULL REFERENCES dbo.Stations(StationId),
    EndStation    int          NOT NULL REFERENCES dbo.Stations(StationId),
    StartedAt     datetime2(0) NOT NULL,
    DurationMin   smallint     NOT NULL,
    RiderType     varchar(10)  NOT NULL,  -- member / casual
    FareEur       decimal(6,2) NOT NULL
);
CREATE TABLE dbo.Maintenance (
    MaintenanceId int IDENTITY(1,1) NOT NULL PRIMARY KEY,
    BikeId        int           NOT NULL REFERENCES dbo.Bikes(BikeId),
    OpenedAt      datetime2(0)  NOT NULL,
    ClosedAt      datetime2(0)  NULL,
    Issue         nvarchar(60)  NOT NULL,
    CostEur       decimal(7,2)  NULL
);
GO
-- 24 stations in 6 districts
;WITH n AS (SELECT TOP (24) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i FROM sys.all_objects)
INSERT dbo.Stations
SELECT i,
       CONCAT(CHOOSE((i-1)%6+1,'Harbor','Old Town','Riverside','University','Tech Park','Central'),' ',
              CHOOSE((i-1)/6+1,'North','South','East','West')),
       CHOOSE((i-1)%6+1,'Harbor','Old Town','Riverside','University','Tech Park','Central'),
       12 + (i*7)%18,
       DATEADD(day, -(i*41), '2026-06-01')
FROM n;

-- 400 bikes
;WITH n AS (SELECT TOP (400) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i FROM sys.all_objects)
INSERT dbo.Bikes
SELECT i,
       CHOOSE(i%4+1,'Urban 3','Urban 7','E-Glide','E-Cargo'),
       CASE WHEN i%4 IN (2,3) THEN 1 ELSE 0 END,
       DATEADD(day, -(i*3)%900, '2026-09-01'),
       CASE WHEN i%37=0 THEN 'retired' WHEN i%23=0 THEN 'repair' ELSE 'active' END
FROM n;

-- ~180k rides over Jun-Nov 2026 (deterministic pseudo-random)
;WITH n AS (SELECT TOP (180000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
            FROM sys.all_objects a CROSS JOIN sys.all_objects b)
INSERT dbo.Rides (BikeId, StartStation, EndStation, StartedAt, DurationMin, RiderType, FareEur)
SELECT 1 + (i*7919)%400,
       1 + (i*31)%24,
       1 + (i*17 + i/5)%24,
       DATEADD(minute, (i*13)%1440, DATEADD(day, (i*97)%180, '2026-06-01')),
       3 + (i*53)%55,
       CASE WHEN i%10 < 7 THEN 'member' ELSE 'casual' END,
       CAST(1.00 + ((i*53)%55)*0.12 AS decimal(6,2))
FROM n;

-- maintenance tickets, some still open
;WITH n AS (SELECT TOP (900) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i FROM sys.all_objects)
INSERT dbo.Maintenance (BikeId, OpenedAt, ClosedAt, Issue, CostEur)
SELECT 1 + (i*211)%400,
       DATEADD(hour, (i*29)%4300, '2026-06-01'),
       CASE WHEN i%9=0 THEN NULL ELSE DATEADD(hour, (i*29)%4300 + 6 + i%60, '2026-06-01') END,
       CHOOSE(i%6+1,'Flat tire','Brake pads','Battery fault','Chain','Broken lock','Display error'),
       CASE WHEN i%9=0 THEN NULL ELSE CAST(8 + (i*7)%120 AS decimal(7,2)) END
FROM n;
GO
-- Intentionally NO index on Rides(StartedAt) or Rides(BikeId): a tuning target for AI tests.
CREATE VIEW dbo.vStationDailyRides AS
SELECT s.StationName, s.District, CAST(r.StartedAt AS date) AS RideDate,
       COUNT_BIG(*) AS Rides, SUM(r.FareEur) AS RevenueEur
FROM dbo.Rides r JOIN dbo.Stations s ON s.StationId = r.StartStation
GROUP BY s.StationName, s.District, CAST(r.StartedAt AS date);
GO
CREATE PROCEDURE dbo.usp_IdleBikes @Days int = 14
AS
SELECT b.BikeId, b.Model, b.Status, MAX(r.StartedAt) AS LastRide
FROM dbo.Bikes b LEFT JOIN dbo.Rides r ON r.BikeId = b.BikeId
GROUP BY b.BikeId, b.Model, b.Status
HAVING MAX(r.StartedAt) IS NULL OR MAX(r.StartedAt) < DATEADD(day, -@Days, '2026-11-28');
GO
-- Least-privilege login used by the MCP server (read + execute only)
USE master;
IF SUSER_ID('mcp_lab') IS NULL
    CREATE LOGIN mcp_lab WITH PASSWORD = N'$(APP_PASSWORD)', CHECK_POLICY = ON, DEFAULT_DATABASE = BikeShareLab;
GO
USE BikeShareLab;
CREATE USER mcp_lab FOR LOGIN mcp_lab;
ALTER ROLE db_datareader ADD MEMBER mcp_lab;
GRANT EXECUTE ON dbo.usp_IdleBikes TO mcp_lab;
GRANT VIEW DATABASE STATE TO mcp_lab;
GRANT VIEW DEFINITION TO mcp_lab;
GO
SELECT 'Stations' AS T, COUNT(*) AS N FROM dbo.Stations UNION ALL
SELECT 'Bikes', COUNT(*) FROM dbo.Bikes UNION ALL
SELECT 'Rides', COUNT(*) FROM dbo.Rides UNION ALL
SELECT 'Maintenance', COUNT(*) FROM dbo.Maintenance;
GO
