# Run sql\04-measure.sql and print logical reads + elapsed time on dbo.Rides per app query.
#   .\tools\measure.ps1
param([string]$Container = 'sqlserver-ai-lab')
. $PSScriptRoot\lab.ps1
$out = Invoke-LabSql -Container $Container -File (Join-Path $PSScriptRoot '..\sql\04-measure.sql' | Resolve-Path).Path
$rows = @(); $cur = $null
foreach ($line in $out) {
    if ($line -match '^--- (.+)$') { $cur = [ordered]@{ Query = $Matches[1]; LogicalReads = $null; ElapsedMs = 0 }; $rows += $cur; continue }
    if (-not $cur) { continue }
    if ($line -match "Table 'Rides'.*?logical reads (\d+)") { $cur.LogicalReads = [int]$Matches[1] }
    if ($line -match 'elapsed time = (\d+) ms' -and $cur.LogicalReads -ne $null -and $cur.ElapsedMs -eq 0) { $cur.ElapsedMs = [int]$Matches[1] }
}
$rows | ForEach-Object { [pscustomobject]$_ } | Format-Table -AutoSize | Out-String -Stream
