-- One index for suggestions 3 and 5: StartedAt key, the other columns of both queries included.
USE BikeShareLab;
CREATE INDEX IX_Rides_StartedAt ON dbo.Rides (StartedAt)
    INCLUDE (StartStation, FareEur, RiderType, DurationMin);
GO
-- What is left in the missing index DMVs?
SELECT SuggestionId, TableName, EqualityColumns, InequalityColumns
FROM dba.vMissingIndexes;
SELECT COUNT(*) AS SuggestionsLeft FROM dba.vMissingIndexes;
GO
