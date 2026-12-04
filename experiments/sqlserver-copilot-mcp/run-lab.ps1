# SQL Server + AI lab: the cold-room report as T-SQL, then as a read-only SQL MCP Server entity.
# Starts a throwaway SQL Server 2022 container on 127.0.0.1:14335, runs lab.sql and reader.sql,
# checks the reader login's limits, sets up Data API builder in .\work and calls its MCP tools over stdio.
# Passwords are random per run and live only in this process. The container is removed at the end
# (use -Keep to leave it running).
param([switch]$Keep)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$name  = 'coldchain-ai-lab'
$image = 'mcr.microsoft.com/mssql/server:2022-latest'
$port  = 14335

function New-LabPassword { 'Lab' + [guid]::NewGuid().ToString('N').Substring(0, 20) + 'x#9' }
$env:MSSQL_SA_PASSWORD = New-LabPassword
$env:READER_PASSWORD   = New-LabPassword

function Invoke-Sql([string]$User, [string]$Password, [string[]]$SqlArgs) {
    docker exec -e READER_PASSWORD $name /opt/mssql-tools18/bin/sqlcmd -C -S localhost -U $User -P $Password -b @SqlArgs
}

try {
    docker run -d --name $name -e ACCEPT_EULA=Y -e MSSQL_SA_PASSWORD -p "127.0.0.1:${port}:1433" $image | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "docker run failed (is port $port or the name $name already in use?)" }
    $ErrorActionPreference = 'Continue'
    for ($i = 0; $i -lt 60; $i++) {
        Invoke-Sql sa $env:MSSQL_SA_PASSWORD @('-Q', 'SELECT 1') 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { break }
        Start-Sleep -Seconds 2
    }
    $ErrorActionPreference = 'Stop'
    docker cp lab.sql "${name}:/tmp/lab.sql"
    docker cp reader.sql "${name}:/tmp/reader.sql"

    '--- lab.sql (expect FROST-07 = 3, FROST-12 = 2)'
    Invoke-Sql sa $env:MSSQL_SA_PASSWORD @('-i', '/tmp/lab.sql')
    if ($LASTEXITCODE -ne 0) { throw 'lab.sql failed' }
    # sqlcmd reads $(READER_PASSWORD) from the environment
    Invoke-Sql sa $env:MSSQL_SA_PASSWORD @('-i', '/tmp/reader.sql') | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'reader.sql failed' }

    '--- same query with <= at the end (FROST-18 sneaks in)'
    Invoke-Sql sa $env:MSSQL_SA_PASSWORD @('-d', 'ColdChainAiLab', '-Q', "SET NOCOUNT ON; SELECT RoomCode, COUNT(*) AS WarmReadings FROM dbo.CoolerReadings WHERE ObservedAtUtc >= '2026-11-21T22:00:00' AND ObservedAtUtc <= '2026-11-22T06:00:00' AND TempC > 5.0 GROUP BY RoomCode HAVING COUNT(*) > 1 ORDER BY WarmReadings DESC, RoomCode;")

    '--- coldchain_reader limits (view works, the other two should be errors)'
    $ErrorActionPreference = 'Continue'
    foreach ($sql in 'SET NOCOUNT ON; SELECT * FROM dbo.OvernightWarmRooms;', 'SELECT TOP 1 * FROM dbo.CoolerReadings;', 'DELETE FROM dbo.CoolerReadings;') {
        "  $sql"
        Invoke-Sql coldchain_reader $env:READER_PASSWORD @('-d', 'ColdChainAiLab', '-Q', $sql) 2>&1 | ForEach-Object { "    $_" }
    }
    $ErrorActionPreference = 'Stop'

    '--- Data API builder in .\work (local .NET tool, needs the .NET 10 SDK)'
    $env:MSSQL_CONNECTION_STRING = "Server=127.0.0.1,$port;Database=ColdChainAiLab;User ID=coldchain_reader;Password=$($env:READER_PASSWORD);TrustServerCertificate=true"
    if (Test-Path work) { Remove-Item -Recurse -Force work }
    New-Item -ItemType Directory work | Out-Null
    Push-Location work
    try {
        dotnet new tool-manifest | Out-Null
        dotnet tool install microsoft.dataapibuilder --version 2.1.7 | Out-Null
        # The "--" matters: without it dotnet reads "@env(...)" as a response file and init fails.
        dotnet tool run dab -- init --database-type mssql --connection-string "@env('MSSQL_CONNECTION_STRING')" --host-mode Development --mcp.enabled true --rest.enabled false --graphql.enabled false | Out-Null
        dotnet tool run dab -- add WarmRooms --source dbo.OvernightWarmRooms --source.type view --source.key-fields RoomCode --permissions "lab-reader:read" --description "Counts Celsius readings above five per room, from 2026-11-21 22:00 UTC to 2026-11-22 06:00 UTC, exclusive. Includes rooms with at least two warm readings." | Out-Null
        dotnet tool run dab -- update WarmRooms --fields.name RoomCode --fields.description "Unique cooler room code in this report." | Out-Null
        dotnet tool run dab -- update WarmRooms --fields.name WarmReadings --fields.description "Number of readings above five degrees Celsius in the fixed overnight window." | Out-Null
        if (-not (Test-Path dab-config.json)) { throw 'dab init failed' }
    } finally { Pop-Location }

    '--- MCP over stdio (expect FROST-07 = 3, FROST-12 = 2, delete refused, raw table unknown)'
    python call_tool.py work
    if ($LASTEXITCODE -ne 0) { throw 'MCP check failed' }
} finally {
    if (-not $Keep) { docker rm -f $name 2>$null | Out-Null }
    Remove-Item Env:MSSQL_SA_PASSWORD, Env:READER_PASSWORD, Env:MSSQL_CONNECTION_STRING -ErrorAction SilentlyContinue
}
