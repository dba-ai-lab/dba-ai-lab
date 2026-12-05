# Create the lab's secret files with random passwords, OUTSIDE the project folder
# (Copilot agent mode can read workspace files without asking). Values are never printed.
#   .\tools\new-secrets.ps1            create if missing
#   .\tools\new-secrets.ps1 -Rotate    new passwords (then run tools\rotate-passwords.ps1)
param([switch]$Rotate)
$dir = Join-Path $env:USERPROFILE '.pglab'
function New-Pw { -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 24 | ForEach-Object { [char]$_ }) }
if ((Test-Path "$dir\postgres.env") -and -not $Rotate) { "$dir already has the secrets, keeping them"; return }
New-Item -ItemType Directory -Force $dir | Out-Null
$admin = New-Pw; $reader = New-Pw
"POSTGRES_PASSWORD=$admin`nMCP_READER_PASSWORD=$reader`n" | Set-Content -NoNewline -Encoding ascii "$dir\postgres.env"
"PGADMIN_DEFAULT_PASSWORD=$(New-Pw)`n" | Set-Content -NoNewline -Encoding ascii "$dir\pgadmin.env"
"DATABASE_URI=postgresql://mcp_reader:$reader@pglab-postgres:5432/labdb`n" | Set-Content -NoNewline -Encoding ascii "$dir\mcp.env"
# only the current user may read them
icacls $dir /inheritance:r /grant:r "$($env:USERNAME):(OI)(CI)F" | Out-Null
"postgres.env  created  (POSTGRES_PASSWORD, MCP_READER_PASSWORD)"
"pgadmin.env   created  (PGADMIN_DEFAULT_PASSWORD)"
"mcp.env       created  (DATABASE_URI for the read-only role)"
"folder        %USERPROFILE%\.pglab, outside the project, only you can read it"
