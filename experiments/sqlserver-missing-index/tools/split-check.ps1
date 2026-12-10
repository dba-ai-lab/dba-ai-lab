# Leaf page splits (leaf_allocation_count) and fragmentation of the dbo.Rides indexes.
#   .\tools\split-check.ps1
param([string]$Container = 'sqlserver-ai-lab')
. $PSScriptRoot\lab.ps1
$q = "SET NOCOUNT ON;
SELECT i.name, os.leaf_allocation_count, ps.page_count,
       CAST(ps.avg_page_space_used_in_percent AS decimal(5,1)), CAST(ps.avg_fragmentation_in_percent AS decimal(5,1)), i.fill_factor
FROM sys.indexes i
JOIN sys.dm_db_index_operational_stats(DB_ID(), OBJECT_ID('dbo.Rides'), NULL, NULL) os ON os.index_id = i.index_id
JOIN sys.dm_db_index_physical_stats(DB_ID(), OBJECT_ID('dbo.Rides'), NULL, NULL, 'SAMPLED') ps ON ps.index_id = i.index_id AND ps.index_level = 0
WHERE i.object_id = OBJECT_ID('dbo.Rides') ORDER BY i.index_id;"
Invoke-LabSql -Container $Container -Query $q -Extra @('-W', '-h', '-1', '-s', ',') |
    ConvertFrom-Csv -Header IndexName, LeafPageSplits, Pages, PageFullPct, FragPct, FillFactorPct | Format-Table -AutoSize | Out-String -Stream
