# SQL Server + AI: a cold-room report with Copilot, then as a read-only MCP tool

One question: which cold rooms had more than one reading above 5 °C overnight?

1. As T-SQL you draft with Copilot in SSMS and then review yourself (UTC window, `>=` start, `<` end, `HAVING`).
2. As a view behind Microsoft's SQL MCP Server (Data API builder), so an agent can read the report
   but not the raw sensor table.

Everything is synthetic: 4 rooms, 13 readings. One reading sits exactly on the 06:00 boundary on purpose,
so an inclusive end (`<=`) shows up as a wrong room in the report.

## What you need

- Windows with Docker Desktop, PowerShell and Python 3 (no extra packages)
- Image `mcr.microsoft.com/mssql/server:2022-latest` (pulled on first run, about 2 GB)
- .NET 10 SDK. Data API builder 2.1.7 ships only a `net10.0` build, so .NET 9 alone won't install it.
  The script installs DAB as a local .NET tool in `.\work` (ignored by git).

## Run it

```powershell
.\run-lab.ps1          # starts the container, runs every check, removes the container
.\run-lab.ps1 -Keep    # same, but leaves the container running
```

The script makes random passwords for `sa` and for `coldchain_reader` on every run.
They exist only in that PowerShell process.

## What's in here

| File | What it does |
|---|---|
| `lab.sql` | `ColdChainAiLab` database, `dbo.CoolerReadings` (13 rows), view `dbo.OvernightWarmRooms`, role `WarmRoomsReader` (SELECT on the view only). Stops if the database already exists |
| `reader.sql` | Login `coldchain_reader` in that role. Password comes from `$(READER_PASSWORD)` |
| `call_tool.py` | A tiny JSON-RPC client: starts DAB with `--mcp-stdio`, lists tools, makes four calls. No AI model involved |
| `mcp.json` | The same server for VS Code (`.vscode/mcp.json`) |
| `run-lab.ps1` | Runs all of the above end to end |

## Expected vs. actual (my run, 2026-12-04, SQL Server 2022 CU28, DAB 2.1.7)

| Check | Expected | Actual |
|---|---|---|
| Report query (`<` end) | FROST-07 3, FROST-12 2 | FROST-07 3, FROST-12 2 |
| Same query with `<=` end | FROST-18 shows up | FROST-18 2 shows up |
| Run `lab.sql` a second time | stops | error 50001, nothing changed |
| `coldchain_reader`: SELECT the view | 2 rows | 2 rows |
| `coldchain_reader`: SELECT `CoolerReadings` | refused | Msg 229, permission denied |
| `coldchain_reader`: DELETE `CoolerReadings` | refused | Msg 229, permission denied |
| MCP `describe_entities` | only WarmRooms, READ | only WarmRooms, READ |
| MCP `read_records` WarmRooms | FROST-07 3, FROST-12 2 | FROST-07 3, FROST-12 2 |
| MCP `delete_record` | refused | PermissionDenied |
| MCP `read_records` CoolerReadings | not there | EntityNotFound |

## Two things that bit me

- **`dotnet tool run dab init ... "@env('...')"` fails** with "Response file ... does not exist".
  dotnet reads anything that starts with `@` as a response file. Put `--` after `dab`:
  `dotnet tool run dab -- init ...`. A global install (`dab init ...`) doesn't have this problem.
- **It's `--log-level`, not `--loglevel`** in DAB 2.1.7. With the old spelling DAB prints its help and exits,
  so VS Code just shows the server as stopped.

## Use it from VS Code

1. Run `.\run-lab.ps1 -Keep`, then set your own reader password so you know it:
   `ALTER LOGIN coldchain_reader WITH PASSWORD = '...'` (as `sa`, or from SSMS).
2. In the PowerShell window you start VS Code from, set the connection string, then open `work`:
   ```powershell
   $env:MSSQL_CONNECTION_STRING = "Server=127.0.0.1,14335;Database=ColdChainAiLab;User ID=coldchain_reader;Password=<yours>;TrustServerCertificate=true"
   code .\work
   ```
3. Copy `mcp.json` to `work\.vscode\mcp.json`, run **MCP: List Servers**, start `sql-lab` and ask Copilot
   which rooms had repeated warm readings. Open the tool result and check the two counts yourself.

VS Code re-reads `mcp.json` only when you reopen the window.

## Limits

- 13 rows. It shows the boundary and the permission model, not performance.
- The overnight window is fixed in the view. A real report needs a parameter or a calendar table,
  and a time zone rule written down somewhere.
- A count of warm readings is not "how long it was warm". That needs a sampling interval and a rule for gaps.
- The video's Copilot screens are a walkthrough. This folder checks the SQL and the MCP side for real,
  with a script instead of a model choosing the tool.
- `stdio` keeps the client-to-DAB link local. If the client uses a cloud model, the tool results still go to it.

## Stop / remove

- Without `-Keep` nothing is left behind except `.\work`.
- With `-Keep`: `docker rm -f coldchain-ai-lab`
- Remove the DAB work folder: `Remove-Item -Recurse -Force .\work`
- Remove the image: `docker rmi mcr.microsoft.com/mssql/server:2022-latest`

Blog post: https://www.dba-ai-lab.com/2026/12/sql-server-ai-copilot-drafts-query-mcp.html
Video: https://youtu.be/ckOCZtGxTpE
