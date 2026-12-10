/* SQL Server AI Lab - leave 10 % free space on the leaf pages of the BikeId index, so new rides fit without splitting pages. */
USE BikeShareLab;
ALTER INDEX IX_Rides_BikeId_StartedAt ON dbo.Rides REBUILD WITH (FILLFACTOR = 90);
GO
