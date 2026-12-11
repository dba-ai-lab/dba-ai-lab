# SQL Server missing index suggestions, read with an AI

SQL Server gave me four missing index suggestions for one table. I created one index and all four were gone.
Not because they were fixed: one of them was still a full table scan, 600 times a day.

This experiment runs one simulated day of app traffic against the `BikeShareLab` database, lets an AI agent read
the missing index DMVs through Microsoft's SQL MCP Server with a read-only login, and then measures every index
the DBA creates: logical reads, size, writes, page splits, and what a restart does to the DMVs.

Blog post: [SQL Server Gave Me 4 Missing Index Suggestions. One Index Made Them All Disappear.](https://www.dba-ai-lab.com/2026/12/sql-server-gave-me-4-missing-index.html) · Video: https://youtu.be/wZoBRDW3bgY

**Lab only.** It creates indexes, inserts rows and rebuilds an index in the lab database. Don't run it on a real server.

## Lab card

| | |
|---|---|
| **Problem and risk** | SQL Server gave four missing index suggestions for one table. One index made all four disappear, but one of them was still a full table scan, 600 times a day. |
| **Environment** | SQL Server 2022 in Docker (`sqlserver-ai-lab`, `127.0.0.1:1433`), database `BikeShareLab`, Data API builder 2.1.7 (SQL MCP Server), Node.js, PowerShell 5.1 or 7. |
| **Permission model** | Read-only login `mcp_lab`: `SELECT ON SCHEMA::dba` (three views) and `VIEW SERVER PERFORMANCE STATE`. The `sa` password stays in the container (`tools/run-sql.ps1`). |
| **Run it** | See **Run it** below (exact commands, PowerShell, lab container running). |
| **Expected output** | 4 suggestions on `dbo.Rides` after one app day; one `CREATE INDEX` for #3 and #5 leaves 0; 1,169 logical reads per app query before, 3 / 40 / 66 after. See **What I got**. |
| **Where the AI was wrong** | Not covered in this README. |
| **Measured** | Logical reads, elapsed time, index size, writes, page splits, and what a restart does to the DMVs. Cost: not measured. |
| **Audit log** | `ai/session.md` and `ai/calls/q1..q5.json`; `mcp_call.mjs` logs every request and response to `*-log.json` (ignored by git). |
| **Rollback** | `.\tools\run-sql.ps1 sql\99-cleanup.sql` drops the indexes and views and revokes the server permission. |
| **Do NOT do in production** | The experiment creates indexes, inserts rows and rebuilds an index. Lab only: do not run it on a real server. |
| **Links** | [Post](https://www.dba-ai-lab.com/2026/12/sql-server-gave-me-4-missing-index.html) · [Video](https://youtu.be/wZoBRDW3bgY) · this folder |
| **Last verified** | 2026-12-10, fresh-clone re-test in a separate container. |

## What you need

- The SQL Server lab from [labs/sqlserver](../../labs/sqlserver): SQL Server 2022 in Docker (container
  `sqlserver-ai-lab`, port `127.0.0.1:1433`), the `BikeShareLab` database and the `mcp_lab` login.
- For the AI part: Data API builder 2.1.7 (`dab`) and Node.js, as in the lab README.
- Windows PowerShell 5.1 or PowerShell 7. All tools take `-Container <name>` if your container has another name.

## Files

| Path | What it does |
|---|---|
| `sql/02-missing-index-views.sql` | Three read-only views in a `dba` schema: `vMissingIndexes`, `vMissingIndexQueries`, `vIndexUsage`. Grants `SELECT ON SCHEMA::dba` and `VIEW SERVER PERFORMANCE STATE` to `mcp_lab` |
| `sql/03-app-workload.sql` | One app day, parameterized like a real app: ops dashboard 288 runs, marketing report 12, support screen (`SELECT TOP (20) *`) 600, workshop screen 150, one ad-hoc analyst query |
| `sql/04-measure.sql` | The three app queries with `SET STATISTICS IO, TIME ON` |
| `sql/05-time-index.sql` | One index for suggestions #3 and #5, then counts what is left in the DMVs |
| `sql/06-new-rides.sql` | 500 new rides, inserted one by one (`-Var "START=..."`) |
| `sql/07-fillfactor-90.sql` | Rebuilds the BikeId index with `FILLFACTOR = 90` |
| `sql/99-cleanup.sql` | Drops the indexes and views, revokes the server permission |
| `tools/run-sql.ps1` | Runs one script inside the container as `sa`; the password stays in the container |
| `tools/measure.ps1` | Logical reads and elapsed time per app query |
| `tools/compare-support.ps1` | Support screen: no index vs the index as suggested vs a narrow one |
| `tools/split-check.ps1` | Leaf page splits, pages, page fullness, fragmentation, fill factor |
| `ai/dab-entities.json` | The three read-only DAB entities for the views |
| `ai/add-entities.mjs` | Copies the lab `dab-config.json` and adds those entities |
| `ai/mcp_call.mjs`, `ai/calls/q1..q5.json` | Replays the AI agent's MCP tool calls and logs every request and response |
| `ai/session.md` | The five questions, the tool calls and the AI's answers |

## Run it

From this folder, with the lab container running:

```powershell
# 1. views + read-only permissions for the MCP login
.\tools\run-sql.ps1 sql\02-missing-index-views.sql
# 2. one day of app traffic, then the baseline
.\tools\run-sql.ps1 sql\03-app-workload.sql
.\tools\measure.ps1

# 3. the AI reads the suggestions through SQL MCP Server (read-only login mcp_lab)
node ai\add-entities.mjs ..\..\labs\sqlserver\dab-config.json ai\dab-config.json
$env:MSSQL_CONNECTION_STRING = ((Get-Content $env:USERPROFILE\.sqlserver-ai-lab\lab.env | Select-String '^MSSQL_CONNECTION_STRING=') -split '=',2)[1]
node ai\mcp_call.mjs ai\dab-config.json ai\calls\q1.json q1-log.json
node ai\mcp_call.mjs ai\dab-config.json ai\calls\q2.json q2-log.json

# 4. the DBA creates the indexes and measures
.\tools\run-sql.ps1 sql\05-time-index.sql          # suggestions left: 0
.\tools\compare-support.ps1                         # keeps the narrow index
.\tools\measure.ps1

# 5. day 2: traffic + 500 inserts, then page splits
.\tools\run-sql.ps1 sql\03-app-workload.sql
.\tools\run-sql.ps1 sql\06-new-rides.sql -Var "START=2026-11-28 06:00"
.\tools\split-check.ps1
.\tools\run-sql.ps1 sql\07-fillfactor-90.sql
.\tools\run-sql.ps1 sql\06-new-rides.sql -Var "START=2026-11-29 06:00"
.\tools\split-check.ps1

# 6. restart: the DMVs start from zero
docker restart sqlserver-ai-lab
```

Use `q3.json`, `q4.json` and `q5.json` after steps 3, 5 and 6, like in the video. `ai\dab-config.json` and the
`*-log.json` files are ignored by git.

## What I got

| Step | Result |
|---|---|
| Suggestions after one app day | 4, all on `dbo.Rides`. #7 `(BikeId) INCLUDE` all 6 other columns, 605 seeks, score 69,066. #3 `StartedAt`, 293 seeks. #5 `RiderType, StartedAt`, 17. #1 an ad-hoc query, 1 |
| Baseline | 1,169 logical reads for each app query (clustered scan, 9.13 MB) |
| One `CREATE INDEX` for #3 and #5 | 0 suggestions left. All four cleared, #7 too, before I handled it |
| Support screen | as suggested: 7 reads, 8.60 MB. Narrow `(BikeId, StartedAt DESC)`: 71 reads, 4.27 MB. I kept the narrow one |
| After indexing | 1,169 reads down to 3 / 40 / 66 |
| Day 2 | seeks 602 / 302, 500 updates on every index, 605 key lookups on the PK. #7 came back with cost 0.0702 instead of 1.165 |
| Page splits | 397 leaf page splits on the BikeId index from 500 inserts, pages 57.3 % full, 85.3 % fragmented. StartedAt index: 3 |
| `FILLFACTOR = 90`, 500 more inserts | 0 splits on the BikeId index, 594 pages, 90.3 % full |
| After a restart | 0 missing index rows, every usage counter 0 |

Why the list emptied: when a table's metadata changes (a new index, for example), SQL Server drops all missing index
information for that table. Save the list before your first `CREATE INDEX`.
Docs: [Tune nonclustered indexes with missing index suggestions](https://learn.microsoft.com/en-us/sql/relational-databases/indexes/tune-nonclustered-missing-index-suggestions).

### Fresh-clone re-test (2026-12-10)

Before publishing I ran everything again from a fresh clone, in a separate container with its own port and volume,
then removed it. Same picture: 4 suggestions, 1,169 reads, 7 vs 71 reads at 8.60 vs 4.27 MB, 0 suggestions after
the first index, 397 splits, then 0 with `FILLFACTOR = 90`, and empty DMVs after the restart. Small differences:
the support screen showed 600 seeks instead of 605 and 71 reads after indexing instead of 66 (the first run had a
few extra manual test queries in between), and the suggestion IDs are different. The MCP replay of `q1` and `q2`
through SQL MCP Server as `mcp_lab` returned the same four suggestions and the same query texts.

## Security notes

- The AI only reads, and only through the three views I chose. `mcp_lab` has `SELECT ON SCHEMA::dba` and no write rights.
- On SQL Server 2022 the missing index DMVs need `VIEW SERVER PERFORMANCE STATE`. That permission covers the whole
  instance, so give it to one dedicated login, not to a shared one.
- The AI writes the `CREATE INDEX` script; the DBA reviews it and runs it.
- Connection strings stay outside the repo and the workspace (`%USERPROFILE%\.sqlserver-ai-lab\lab.env`).

## Undo

```powershell
.\tools\run-sql.ps1 sql\99-cleanup.sql
```

This removes the indexes, the views and the server permission. The rides added by `06-new-rides.sql` stay; run the
lab's `01-create-bikeshare-lab.sql` again for a clean database.
