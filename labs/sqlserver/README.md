# SQL Server AI Lab

Local SQL Server lab for testing AI assistants against a real database through MCP.

Blog post: [I Built a SQL Server Lab for AI Tests. AI Agent Read My Passwords!](https://www.dba-ai-lab.com/2026/11/sqlserver-ai-lab-docker-mcp-copilot.html) · Video: https://youtu.be/iURDC-uyCdE

| Part | What | Where |
|---|---|---|
| Database engine | SQL Server 2022 Developer (CU28) in Docker, port `127.0.0.1:1433` only | `docker-compose.yml` |
| Sample data | `BikeShareLab`: 24 stations, 400 bikes, 180k rides, 900 repair tickets, a view and a stored procedure | `sql/01-create-bikeshare-lab.sql` |
| MCP server | Microsoft SQL MCP Server (Data API builder 2.1.7, `dab start --mcp-stdio`) | `dab-config.json`, `mcp/setup-dab.ps1` |
| AI client | VS Code + GitHub Copilot Chat (agent mode) + `ms-mssql.mssql` extension | `.vscode/mcp.json`, `.vscode/settings.json` |

## Why Docker and not a VM

The host has 15 GB RAM and 4 cores. Docker Desktop already gets ~6 GB. SQL Server on Linux needs 2 GB,
so one container (capped at 3 GB, SQL memory limit 2 GB) is enough. A VM would cost a full guest OS for no gain.

## Security choices

- The port is bound to `127.0.0.1`, not to the network.
- Secrets live OUTSIDE the repo and the VS Code workspace: `%USERPROFILE%\.sqlserver-ai-lab\lab.env` (`MSSQL_SA_PASSWORD`, `MSSQL_APP_PASSWORD`, `MSSQL_CONNECTION_STRING`), folder ACL = current user only.
  Why: in the first test Copilot (agent mode) read the workspace `.env` without asking, then proposed a terminal command that used it to connect directly. Both passwords were rotated right after.
- `tools/labsql.ps1` runs sqlcmd inside the container; the sa password never appears on the host command line.
- The MCP server logs in as `mcp_lab`: `db_datareader` + `EXECUTE` on one procedure + `VIEW DATABASE STATE`. No write rights.
  The DAB role `anonymous` also only has `read` / `execute`, so the write tools (`create_record`, ...) fail twice over.
- REST, GraphQL and OpenTelemetry export are switched off in `dab-config.json`: MCP over stdio only.

## Setup from scratch

```powershell
# 1. SQL Server
docker compose up -d
# 2. sample database + least-privilege login
$appPw = ((Get-Content $env:USERPROFILE\.sqlserver-ai-lab\lab.env | Select-String '^MSSQL_APP_PASSWORD=') -split '=',2)[1]
.\tools\labsql.ps1 -b -i /lab-sql/01-create-bikeshare-lab.sql -v APP_PASSWORD="$appPw"
# 3. SQL MCP Server (needs .NET 10 SDK: winget install Microsoft.DotNet.SDK.10)
dotnet tool install --global microsoft.dataapibuilder
Get-Content $env:USERPROFILE\.sqlserver-ai-lab\lab.env | ForEach-Object { $k, $v = $_ -split '=', 2; Set-Item "env:$k" $v }
.\mcp\setup-dab.ps1
node mcp/test-mcp.mjs        # smoke test: tools/list, describe_entities, read_records
# 4. VS Code
code --install-extension ms-mssql.mssql
code .                        # trust the folder, then start "sql-mcp-server" from .vscode/mcp.json
```

Notes found on the way:
- DAB 2.1.x ships only `net10.0` tool binaries; with only .NET 9 the install fails with
  "Settings file 'DotnetToolSettings.xml' was not found in the package".
- The Microsoft quickstart shows `--loglevel`; DAB 2.1.7 wants `--log-level`.
- Use `127.0.0.1,1433` in connection strings; `localhost` timed out (IPv6 first, port bound to IPv4).
- VS Code was started before `dotnet tool install` changed PATH: `dab: program not found`. `.vscode/mcp.json` uses the full path to `Microsoft.DataApiBuilder.exe` (`dab.cmd` and `${userHome}` did not work in VS Code 1.148). Replace `YOUR_USER` in `.vscode/mcp.json` with your Windows user name (both lines), and the version folder if your DAB is newer. VS Code re-reads `mcp.json` only when the window is reopened.

## Always on

- Container: `restart: unless-stopped` (Docker restarts SQL Server if it crashes).
- Log on: scheduled task `SQLServerAILab-Autostart` runs `tools/autostart.ps1` hidden: starts Docker Desktop, waits for the engine, `docker compose up -d`.

Stop / disable / remove:

```powershell
docker compose stop                                              # stop now
Disable-ScheduledTask -TaskName SQLServerAILab-Autostart          # no auto start
Unregister-ScheduledTask -TaskName SQLServerAILab-Autostart -Confirm:$false
docker compose down -v                                           # remove container AND data volume
```
