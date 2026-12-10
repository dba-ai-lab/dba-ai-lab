# Support screen query: no index vs the index exactly as suggested vs a narrow index that also covers the ORDER BY.
# Leaves the narrow index IX_Rides_BikeId_StartedAt in place.
#   .\tools\compare-support.ps1
param([string]$Container = 'sqlserver-ai-lab')
. $PSScriptRoot\lab.ps1
function Q([string]$q) { Invoke-LabSql -Container $Container -Query "SET NOCOUNT ON; $q" -Extra @('-W', '-h', '-1') }
function Get-Reads([string]$hint = '') {
    $o = Q "SET STATISTICS IO ON; EXEC sp_executesql N'SELECT TOP (20) * FROM dbo.Rides $hint WHERE BikeId = @bike ORDER BY StartedAt DESC;', N'@bike int', 117;"
    foreach ($l in $o) { if ($l -match "Table 'Rides'.*?logical reads (\d+)") { return [int]$Matches[1] } }
}
function Get-Size([string]$where) { Q "SELECT SizeMB FROM dba.vIndexUsage WHERE $where" | Select-Object -First 1 }
$rows = @()
$rows += [pscustomobject]@{ Option = 'no index (clustered scan)'; IndexMB = (Get-Size "TableName = 'dbo.Rides' AND IndexType = 'CLUSTERED'"); LogicalReads = (Get-Reads 'WITH (INDEX(1))') }
Q "CREATE INDEX IX_Rides_BikeId_Wide ON dbo.Rides (BikeId) INCLUDE (StartStation, EndStation, StartedAt, DurationMin, RiderType, FareEur);" | Out-Null
$rows += [pscustomobject]@{ Option = 'as suggested: (BikeId) INCLUDE 6 columns'; IndexMB = (Get-Size "IndexName = 'IX_Rides_BikeId_Wide'"); LogicalReads = (Get-Reads) }
Q "DROP INDEX IX_Rides_BikeId_Wide ON dbo.Rides;" | Out-Null
Q "CREATE INDEX IX_Rides_BikeId_StartedAt ON dbo.Rides (BikeId, StartedAt DESC);" | Out-Null
$rows += [pscustomobject]@{ Option = 'narrow: (BikeId, StartedAt DESC)'; IndexMB = (Get-Size "IndexName = 'IX_Rides_BikeId_StartedAt'"); LogicalReads = (Get-Reads) }
$rows | Format-Table -AutoSize | Out-String -Stream
