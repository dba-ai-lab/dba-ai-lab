# PostgreSQL + AI lab: pgvector cosine search and a read-only MCP Toolbox tool.
# Starts a throwaway PostgreSQL 17 + pgvector container on 127.0.0.1:55432, loads the data,
# runs the vector search, checks the reader role's limits and calls the MCP tool over stdio.
# Passwords are random per run and live only in this process. The container is removed at the end
# (use -Keep to leave it running).
param([switch]$Keep)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$name = 'pg-ai-lab'

if (-not (Test-Path .\toolbox.exe)) {
    throw 'toolbox.exe is missing. Download MCP Toolbox v1.16.0 for Windows from the official release and put it next to this script (see README).'
}

$env:POSTGRES_PASSWORD = [guid]::NewGuid().ToString('N')
$env:SUPPORT_READER_PASSWORD = [guid]::NewGuid().ToString('N')
try {
    docker run -d --name $name -p 127.0.0.1:55432:5432 -e POSTGRES_PASSWORD -e POSTGRES_DB=support_lab pgvector/pgvector:pg17 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'docker run failed (is port 55432 or the name pg-ai-lab already in use?)' }
    for ($i = 0; $i -lt 40; $i++) {
        docker exec $name pg_isready -h 127.0.0.1 -U postgres -d support_lab 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { break }
        Start-Sleep -Seconds 2
    }
    Start-Sleep -Seconds 3   # the image restarts once after init

    '--- load lab.sql'
    $setup = "\getenv reader_password SUPPORT_READER_PASSWORD`n" + (Get-Content -Raw lab.sql)
    $setup | docker exec -i -e SUPPORT_READER_PASSWORD $name psql -X -q -v ON_ERROR_STOP=1 -U postgres -d support_lab
    if ($LASTEXITCODE -ne 0) { throw 'lab.sql failed' }

    '--- pgvector cosine search (expect 201 = 0.000, 203 = 0.400)'
    Get-Content -Raw search.sql | docker exec -i $name psql -X -v ON_ERROR_STOP=1 -U postgres -d support_lab

    '--- support_reader limits (each line should be an error)'
    $ErrorActionPreference = 'Continue'
    foreach ($sql in 'DELETE FROM support.tickets;', 'SELECT * FROM runbooks;', 'SELECT pg_sleep(5);') {
        docker exec -e PGPASSWORD=$env:SUPPORT_READER_PASSWORD $name psql -X -h 127.0.0.1 -U support_reader -d support_lab -c $sql 2>&1 |
            ForEach-Object { "  $sql -> $_" }
    }
    $ErrorActionPreference = 'Stop'

    '--- MCP tool ticket-counts-by-queue {"status":"open"} (expect Billing 6, Access 3, Delivery 2)'
    python call_tool.py
    if ($LASTEXITCODE -ne 0) { throw 'MCP call failed' }
} finally {
    if (-not $Keep) { docker rm -f $name 2>$null | Out-Null }
    Remove-Item Env:SUPPORT_READER_PASSWORD, Env:POSTGRES_PASSWORD -ErrorAction SilentlyContinue
}
