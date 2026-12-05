# Apply new passwords from %USERPROFILE%\.pglab to the running lab and restart what reads them.
$dir = Join-Path $env:USERPROFILE '.pglab'
$kv = @{}; Get-Content "$dir\postgres.env" | ForEach-Object { $k, $v = $_ -split '=', 2; if ($k) { $kv[$k] = $v } }
"ALTER ROLE postgres PASSWORD '$($kv.POSTGRES_PASSWORD)'; ALTER ROLE mcp_reader PASSWORD '$($kv.MCP_READER_PASSWORD)';" |
    docker exec -i pglab-postgres psql -q -U postgres -d labdb -v ON_ERROR_STOP=1
docker compose up -d --force-recreate --wait 2>&1 | Select-String 'Healthy|Started|error' | ForEach-Object { "$_".Trim() }
"passwords rotated"
