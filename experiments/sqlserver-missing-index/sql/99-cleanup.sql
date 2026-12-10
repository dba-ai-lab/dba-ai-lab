/* SQL Server AI Lab - undo this experiment: drop the two indexes, the dba views and the server permission. */
USE BikeShareLab;
DROP INDEX IF EXISTS IX_Rides_StartedAt ON dbo.Rides;
DROP INDEX IF EXISTS IX_Rides_BikeId_StartedAt ON dbo.Rides;
DROP INDEX IF EXISTS IX_Rides_BikeId_Wide ON dbo.Rides;
DROP VIEW IF EXISTS dba.vMissingIndexes, dba.vMissingIndexQueries, dba.vIndexUsage;
GO
USE master;
REVOKE VIEW SERVER PERFORMANCE STATE FROM mcp_lab;
GO
