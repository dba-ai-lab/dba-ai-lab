/* SQL Server AI Lab - missing index tuning lab.
   Read-only DBA views over the missing index and index usage DMVs, exposed to the AI through the SQL MCP Server.
   The AI can read suggestions; only the DBA creates indexes.
   Docs: https://learn.microsoft.com/en-us/sql/relational-databases/indexes/tune-nonclustered-missing-index-suggestions */
SET NOCOUNT ON;
USE BikeShareLab;
GO
IF SCHEMA_ID('dba') IS NULL EXEC('CREATE SCHEMA dba');
GO
CREATE OR ALTER VIEW dba.vMissingIndexes AS
SELECT  d.index_handle                         AS SuggestionId,
        OBJECT_SCHEMA_NAME(d.object_id) + '.' + OBJECT_NAME(d.object_id) AS TableName,
        d.equality_columns                     AS EqualityColumns,
        d.inequality_columns                   AS InequalityColumns,
        d.included_columns                     AS IncludedColumns,
        s.user_seeks                           AS UserSeeks,
        s.user_scans                           AS UserScans,
        s.last_user_seek                       AS LastUserSeek,
        CAST(s.avg_total_user_cost AS decimal(12,4)) AS AvgQueryCost,
        CAST(s.avg_user_impact AS decimal(5,2))       AS AvgImpactPct,
        CAST(s.avg_total_user_cost * s.avg_user_impact * (s.user_seeks + s.user_scans) AS decimal(18,1)) AS ImprovementMeasure
FROM sys.dm_db_missing_index_details d
JOIN sys.dm_db_missing_index_groups g        ON g.index_handle = d.index_handle
JOIN sys.dm_db_missing_index_group_stats s   ON s.group_handle = g.index_group_handle
WHERE d.database_id = DB_ID();
GO
CREATE OR ALTER VIEW dba.vMissingIndexQueries AS
SELECT  d.index_handle                         AS SuggestionId,
        OBJECT_SCHEMA_NAME(d.object_id) + '.' + OBJECT_NAME(d.object_id) AS TableName,
        CONVERT(varchar(18), q.query_hash, 1)  AS QueryHash,
        q.user_seeks + q.user_scans            AS Executions,
        CAST(q.avg_total_user_cost AS decimal(12,4)) AS AvgQueryCost,
        CAST(q.avg_user_impact AS decimal(5,2))       AS AvgImpactPct,
        LTRIM(SUBSTRING(t.text, q.last_statement_start_offset / 2 + 1,
              (CASE q.last_statement_end_offset WHEN -1 THEN DATALENGTH(t.text)
                    ELSE q.last_statement_end_offset END - q.last_statement_start_offset) / 2 + 1)) AS QueryText
FROM sys.dm_db_missing_index_details d
JOIN sys.dm_db_missing_index_groups g            ON g.index_handle = d.index_handle
JOIN sys.dm_db_missing_index_group_stats_query q ON q.group_handle = g.index_group_handle
CROSS APPLY sys.dm_exec_sql_text(q.last_sql_handle) t
WHERE d.database_id = DB_ID();
GO
CREATE OR ALTER VIEW dba.vIndexUsage AS
SELECT  OBJECT_SCHEMA_NAME(i.object_id) + '.' + OBJECT_NAME(i.object_id) AS TableName,
        i.name                                 AS IndexName,
        i.type_desc                            AS IndexType,
        STUFF((SELECT ', ' + c.name FROM sys.index_columns ic JOIN sys.columns c
                 ON c.object_id = ic.object_id AND c.column_id = ic.column_id
               WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id AND ic.is_included_column = 0
               ORDER BY ic.key_ordinal FOR XML PATH('')), 1, 2, '') AS KeyColumns,
        STUFF((SELECT ', ' + c.name FROM sys.index_columns ic JOIN sys.columns c
                 ON c.object_id = ic.object_id AND c.column_id = ic.column_id
               WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id AND ic.is_included_column = 1
               ORDER BY c.name FOR XML PATH('')), 1, 2, '') AS IncludedColumns,
        ISNULL(u.user_seeks, 0)   AS UserSeeks,
        ISNULL(u.user_scans, 0)   AS UserScans,
        ISNULL(u.user_lookups, 0) AS UserLookups,
        ISNULL(u.user_updates, 0) AS UserUpdates,
        CAST(ps.used_page_count * 8 / 1024.0 AS decimal(9,2)) AS SizeMB
FROM sys.indexes i
JOIN (SELECT object_id, index_id, SUM(used_page_count) AS used_page_count
      FROM sys.dm_db_partition_stats GROUP BY object_id, index_id) ps
     ON ps.object_id = i.object_id AND ps.index_id = i.index_id
LEFT JOIN sys.dm_db_index_usage_stats u
     ON u.database_id = DB_ID() AND u.object_id = i.object_id AND u.index_id = i.index_id
WHERE OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1 AND i.index_id > 0;
GO
GRANT SELECT ON SCHEMA::dba TO mcp_lab;
GO
-- SQL Server 2022: these DMVs need VIEW SERVER PERFORMANCE STATE (server level, read-only).
USE master;
GRANT VIEW SERVER PERFORMANCE STATE TO mcp_lab;
GO
