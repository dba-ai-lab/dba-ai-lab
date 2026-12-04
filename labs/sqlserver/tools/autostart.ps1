# Started at log on by the "SQLServerAILab-Autostart" scheduled task (hidden).
# Starts Docker Desktop if needed, waits for the engine, then brings the lab container up.
# The container itself has restart: unless-stopped, so Docker restarts it if SQL Server crashes.
$repo = Split-Path $PSScriptRoot -Parent
$log  = Join-Path $repo 'autostart.log'
function Write-Log($m) { "$(Get-Date -Format s) $m" | Out-File -Append -Encoding utf8 $log }

$dd = Join-Path $env:ProgramFiles 'Docker\Docker\Docker Desktop.exe'
if (-not (Get-Process 'Docker Desktop' -ErrorAction SilentlyContinue) -and (Test-Path $dd)) {
    Write-Log 'starting Docker Desktop'
    Start-Process $dd
}
$deadline = (Get-Date).AddMinutes(10)
do {
    docker info --format '{{.ServerVersion}}' *> $null
    if ($LASTEXITCODE -eq 0) { break }
    Start-Sleep -Seconds 10
} while ((Get-Date) -lt $deadline)

Set-Location $repo
docker compose up -d *>> $log
Write-Log "compose up exit=$LASTEXITCODE"
