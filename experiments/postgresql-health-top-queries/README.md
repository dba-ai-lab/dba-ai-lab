# PostgreSQL health check and top queries, read by an AI

One question: if I let an AI look at my PostgreSQL lab after a rushed release, what does it find, and what can't it do?

The AI only reads. It talks to the database through Postgres MCP Pro in restricted mode, as the read-only role
`mcp_reader` from [labs/postgres](../../labs/postgres). Every fix and every measurement is done by the DBA.

## What you need

- The PostgreSQL lab from [labs/postgres](../../labs/postgres), running (`docker compose up -d --wait`),
  with its Python venv (`pip install mcp`) for the MCP client
- About 15 minutes: two 5-minute pgbench runs plus the checks

## Run it

From `labs\postgres`, step by step:

```powershell
$exp = '..\..\experiments\postgresql-health-top-queries'

# 1. The "weekend release": new holds table, migrated IDs, and the leftovers (one statement fails on purpose)
Get-Content $exp\01-weekend-release.sql | docker exec -i pglab-postgres psql -U postgres -d labdb

# 2. Start counting from zero, then run one app day (pgbench, 300 s, 4 clients, 6 app screens)
docker exec pglab-postgres psql -U postgres -d labdb -c "SELECT pg_stat_statements_reset();" -c "SELECT pg_stat_reset();"
& $exp\run-workload.ps1 -Seconds 300 -Clients 4

# 3. The AI side: each calls\*.json is a list of MCP tool calls, out.json keeps the answers
.venv\Scripts\python $exp\mcp_call.py $exp\calls\1-health-check.json out-1.json
.venv\Scripts\python $exp\mcp_call.py $exp\calls\2-invalid-index-and-fk.json out-2.json
.venv\Scripts\python $exp\mcp_call.py $exp\calls\3-vacuum-and-hot.json out-3.json
.venv\Scripts\python $exp\mcp_call.py $exp\calls\4-top-queries.json out-4.json

# 4. The index advisor refuses until statistics are fresh. The AI can't ANALYZE, so the DBA does
docker exec pglab-postgres psql -U postgres -d labdb -c "ANALYZE;"
.venv\Scripts\python $exp\mcp_call.py $exp\calls\5-index-advisor.json out-5.json
.venv\Scripts\python $exp\mcp_call.py $exp\calls\5b-hypothetical-index.json out-5b.json

# 5. The DBA's fixes, then the same app day again
Get-Content $exp\02-dba-fixes.sql | docker exec -i pglab-postgres psql -U postgres -d labdb
docker exec pglab-postgres psql -U postgres -d labdb -c "SELECT pg_stat_statements_reset();"
& $exp\run-workload.ps1 -Seconds 300 -Clients 4
.venv\Scripts\python $exp\mcp_call.py $exp\calls\6-recheck.json out-6.json
.venv\Scripts\python $exp\mcp_call.py $exp\calls\6b-recheck-sections.json out-6b.json
```

## What's in here

| File | What it does |
|---|---|
| `01-weekend-release.sql` | `holds` table with a plain `serial` moved to 1,990,000,000, 60,619 migrated holds (some duplicated), a `NOT VALID` foreign key, a `CREATE UNIQUE INDEX CONCURRENTLY` that fails and leaves an invalid index, a covered duplicate index, an unused index on `loans(due_on)`, autovacuum off on `loans` |
| `workload/*.sql` | Six pgbench scripts, one per app screen: book card, returns desk (next hold), member page, renewal UPDATE, shelf count, genre report |
| `run-workload.ps1` | Copies the scripts into the container and runs pgbench with weights 60/25/20/15/10/1 |
| `mcp_call.py` | A small MCP client: calls the tools in a list over SSE and saves every answer. No AI model involved |
| `calls/*.json` | The tool calls: health check by section, duplicates and orphans, vacuum and HOT stats, top queries, index advisor, hypothetical index, re-check |
| `02-dba-fixes.sql` | Drops the three bad indexes, validates the FK, moves `hold_id` and its sequence to bigint, two partial indexes (built concurrently), autovacuum back on, `VACUUM (ANALYZE)` |

## Expected vs. actual (my run, 2026-11-30, PostgreSQL 17.12, Postgres MCP Pro Docker image)

| Check | Expected | Actual |
|---|---|---|
| Unique index build on `holds(book_id, member_id)` | fails on duplicates | failed, key (12279, 5039); 20,206 duplicate pairs |
| `analyze_db_health` with `health_type: all` | full report | **crashed**: looked for `public.holds_hold_id_seq`, the sequence is in `library` |
| Same checks one section at a time | invalid index, covered index, unused index, NOT VALID FK | all four found |
| Sequence use (`pg_sequences`) | over 90 % | integer at 92.7 %, 157,423,028 values left |
| Dead rows on `loans` | not in the health check (it only checks wraparound) | 7,148 dead, `autovacuum_enabled=false` |
| HOT updates of the renewal | none while `loans_due_on_idx` exists | 7,148 updates, 0 HOT |
| Top query by total time | member page | 9,535 calls, 84.1 ms mean, 801.8 s total |
| Index advisor right after `pg_stat_reset()` | refuses | "Statistics are not up-to-date", OK after `ANALYZE` |
| `EXPLAIN ANALYZE` through MCP | blocked in restricted mode | blocked |
| App day before vs. after the fixes | faster | 208.9 → 1,960.8 tps; member page 85.6 → 0.81 ms |
| HOT renewals after dropping the unused index | most of them | 61,558 of 67,242 (91.5 %) |
| Full health check after the fixes | clean | still crashed on the same schema lookup (tool bug), every section clean |

Re-tested on 2026-12-05 from a fresh clone of this repo (new lab, both app days at 120 s): same failures, same findings,
92.7 % sequence, 0 HOT before / 84 % HOT after, 220.6 → 1,853.8 tps.

Your numbers will differ on other hardware. The pattern should not.

## Things to know

- `pg_stat_reset()` also clears the analyze info. That is why the advisor refused until `ANALYZE`.
  For the second run I reset only `pg_stat_statements`.
- The MCP server's own queries (marked `/* crystaldba */`) show up in `pg_stat_statements` too.
- `hypothetical_indexes` worked with `"table": "loans"` and failed with `"library.loans"`.
- On a big table, `ALTER COLUMN ... TYPE bigint` rewrites the table under an exclusive lock. Plan a window.
- The index advisor's picks can change between runs: my first run suggested `loans(returned_on, member_id)`,
  a clean re-run suggested `loans(returned_on, member_id, book_id)`. I used partial indexes either way.
- Running a second copy of the lab next to the first one? `run-workload.ps1 -Container <name>` and the
  `MCP_URL` environment variable (default `http://127.0.0.1:8000/sse`) point the scripts at it.
- The duplicate holds stay in the table. Whether a member may hold the same book twice is the app team's call.

## Undo

The scenario only touches `labdb`. To start the lab from scratch: `docker compose down -v` in `labs\postgres`
(this deletes the lab data), then `docker compose up -d --wait`.

Blog post: https://www.dba-ai-lab.com/2026/12/postgresql-ai-i-broke-my-lab-with-one.html
Video: https://youtu.be/183Jy3_K5_U
