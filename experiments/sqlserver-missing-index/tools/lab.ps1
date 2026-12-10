# Shared helper: run sqlcmd inside the lab container as sa. The password stays inside the container
# (tools\labsql.sh reads MSSQL_SA_PASSWORD there), it is never typed on the host.
#   . $PSScriptRoot\lab.ps1
function Invoke-LabSql {
    param([string]$Container = 'sqlserver-ai-lab', [string]$Query, [string]$File, [string[]]$Var, [string[]]$Extra)
    docker cp (Join-Path $PSScriptRoot 'labsql.sh') "${Container}:/tmp/labsql.sh" | Out-Null
    $a = @()
    if ($File) {   # every script starts with its own USE statement
        docker cp $File "${Container}:/tmp/lab-step.sql" | Out-Null
        $a += @('-i', '/tmp/lab-step.sql')
    } else { $a += @('-d', 'BikeShareLab', '-Q', $Query) }
    foreach ($v in $Var) { $a += @('-v', $v) }
    if ($Extra) { $a += $Extra }
    docker exec $Container bash /tmp/labsql.sh @a 2>&1 | ForEach-Object { "$_" }
}
