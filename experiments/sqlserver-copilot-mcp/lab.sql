:ON ERROR EXIT
-- Run in sqlcmd or SSMS SQLCMD Mode on a dedicated SQL Server lab instance.
-- This creates a new database and stops if the name is already taken.
USE master;
GO
IF DB_ID(N'ColdChainAiLab') IS NOT NULL
    THROW 50001, 'ColdChainAiLab already exists. Use a fresh lab instance.', 1;
CREATE DATABASE ColdChainAiLab;
GO
-- Run scripts with sqlcmd -b or use SQLCMD Mode in SSMS.
USE ColdChainAiLab;
GO
CREATE TABLE dbo.CoolerReadings (
    RoomCode varchar(12) NOT NULL,
    ObservedAtUtc datetime2(0) NOT NULL,
    TempC decimal(4,1) NOT NULL,
    CONSTRAINT PK_CoolerReadings PRIMARY KEY (RoomCode, ObservedAtUtc)
);
INSERT dbo.CoolerReadings (RoomCode, ObservedAtUtc, TempC) VALUES
('FROST-07','2026-11-21T21:59:59', 6.8),
('FROST-07','2026-11-21T22:00:00', 5.4),
('FROST-07','2026-11-22T01:15:00', 6.0),
('FROST-07','2026-11-22T04:05:00', 5.9),
('FROST-07','2026-11-22T05:40:00', 4.7),
('FROST-12','2026-11-21T22:10:00', 5.6),
('FROST-12','2026-11-22T01:45:00', 5.0),
('FROST-12','2026-11-22T05:59:59', 5.8),
('FROST-18','2026-11-22T02:30:00', 6.1),
('FROST-18','2026-11-22T03:30:00', 4.9),
('FROST-18','2026-11-22T06:00:00', 6.3),
('FROST-23','2026-11-22T00:00:00', 4.1),
('FROST-23','2026-11-22T03:00:00', 4.5);
GO
CREATE VIEW dbo.OvernightWarmRooms
AS
    SELECT RoomCode, COUNT(*) AS WarmReadings
    FROM dbo.CoolerReadings
    WHERE ObservedAtUtc >= '2026-11-21T22:00:00'
      AND ObservedAtUtc <  '2026-11-22T06:00:00'
      AND TempC > 5.0
    GROUP BY RoomCode
    HAVING COUNT(*) > 1;
GO
CREATE ROLE WarmRoomsReader;
GRANT SELECT ON OBJECT::dbo.OvernightWarmRooms TO WarmRoomsReader;

SELECT RoomCode, WarmReadings
FROM dbo.OvernightWarmRooms
ORDER BY WarmReadings DESC, RoomCode;
