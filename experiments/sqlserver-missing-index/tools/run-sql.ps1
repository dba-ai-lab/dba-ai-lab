# Run one script of this experiment inside the lab container.
#   .\tools\run-sql.ps1 sql\03-app-workload.sql
#   .\tools\run-sql.ps1 sql\06-new-rides.sql -Var "START=2026-11-28 06:00"
param([Parameter(Mandatory)][string]$File, [string]$Container = 'sqlserver-ai-lab', [string[]]$Var)
. $PSScriptRoot\lab.ps1
Invoke-LabSql -Container $Container -File (Resolve-Path $File).Path -Var $Var -Extra @('-b')
