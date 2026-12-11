# Unused indexes and forgotten tables, found by an AI

One question: can an AI, reading the data dictionary through the SQLcl MCP server, tell me which indexes and tables
nobody uses, and which of them I can actually drop?

Short answer from my run: it found 12 of 18 indexes with zero accesses, then told me not to drop them all. Five were
primary keys, one was the only index on a foreign key, and the indexes were only 34 minutes old. It found a real
duplicate index (17,360 block changes, 0 reads), four leftover tables from 2020 to 2022, and one trap: the table with
zero reads was the parent of the bookings table. Nothing was dropped. The AI only wrote the DDL as a suggestion.

Blog post: [I Asked AI Which Indexes I Could Drop. It Said No.](https://www.dba-ai-lab.com/2026/12/i-asked-ai-which-indexes-i-could-drop.html) · Video: https://youtu.be/JC0F9i6PhEo

## Lab card

| | |
|---|---|
| **Problem and risk** | Can an AI tell which indexes and tables nobody uses, and which of them are safe to drop? Risk: dropping an index that supports a foreign key or a month-end job. |
| **Environment** | Oracle 26ai Free in Docker (`oracle-free`, PDB `FREEPDB1`), schema `HOTELAPP` with synthetic hotel booking data, SQLcl MCP server, Claude Opus 5.5. |
| **Permission model** | The AI reads the data dictionary through SQLcl MCP; `ai/copilot-instructions.md` tells it read-only, DDL only as a suggestion. The lab connection is SYSTEM to keep it simple; anywhere else use a monitoring user with only the grants it needs. `HOTELAPP` is a schema-only account (no authentication). |
| **Run it** | See **Run it** below (exact commands, PowerShell, from this folder). Then **Ask the AI**: five plain sentences. |
| **Expected output** | 12 of 18 indexes with 0 accesses (7 non-unique, 5 primary keys); the AI says do not drop them all; 1 duplicate index (17,360 block changes, 0 reads); old leftover tables; the zero-read table `ROOMS` is the parent of `BOOKINGS`. Your numbers will differ a little, the picture should be the same. |
| **Where the AI was wrong** | None in this run. It said "zero only means zero while tracking was on". The weak point is the data: indexes were only 34 minutes old. |
| **Measured** | Index accesses and block changes from `DBA_INDEX_USAGE` and `V$SEGMENT_STATISTICS`, space that would come back (about 52 MB of 205 MB). Cost: not measured. |
| **Audit log** | `ai/session/q1.md` to `q5.md`: every SQL the AI sent, the result as it came back, and the answer. |
| **Rollback** | Nothing was dropped. Undo and clean up with the commands in **Clean up** below (`09_tracking_off.sql`, `99_cleanup.sql`). |
| **Do NOT do in production** | Do not set underscore parameters on a real database. Never drop on a short window: invisible first, a full business cycle, then drop, with a way back (Data Pump export or a tested backup). |
| **Links** | [Post](https://www.dba-ai-lab.com/2026/12/i-asked-ai-which-indexes-i-could-drop.html) · [Video](https://youtu.be/JC0F9i6PhEo) · this folder |
| **Last verified** | 2026-12-08, fresh-clone re-test (13 of 18 indexes at 0 accesses, the picture was the same). |

## What's in the lab

`HOTELAPP`, a small hotel booking app in `FREEPDB1`. All data is synthetic.

| Kind | Objects |
|---|---|
| Live tables | `GUESTS` 60,000 · `ROOMS` 1,800 · `BOOKINGS` 450,000 · `INVOICES` ~427,500 · `ROOM_RATES` 640 · `CHANNEL_SYNC_LOG` (written, never read) |
| Leftovers | `BOOKINGS_2019_BKP` (old backup) · `GUESTS_OLD` (copy) · `TMP_RATE_IMPORT` (one-off import) · `PROMO_CODES` (expired) |
| Extra indexes | 10, each with a reason in `lab/01_setup_hotelapp.sql`: used, redundant, dead screen, FK support, month-end job |

`lab/02_workload.sql` is the app in one procedure: email login, my bookings, room availability, rate lookup, dunning
list, a channel log insert, a new booking every 5th loop, a payment every 7th. `lab/04_run_app.sql` is one app
session; the run starts 3 of them for 20 minutes.

Index usage tracking is sampled by default. For this lab `lab/03_tracking_on.sql` switches it to count every access
(undocumented parameter, memory only, lab only) and turns Heat Map on. `lab/09_tracking_off.sql` puts both back.

## What you need

- The Oracle lab from [labs/oracle](../../labs/oracle) running (container `oracle-free`, 26ai Free, PDB `FREEPDB1`)
- About 250 MB free in `USERS`
- For the AI part: SQLcl with its MCP server and an AI chat that can use MCP tools (VS Code agent mode, Claude Code, ...)

The scripts run as SYSDBA through `docker exec`, so you don't type any password. `HOTELAPP` is a schema-only
account (`no authentication`): nobody can log in as it.

## Run it

PowerShell, from this folder:

```powershell
Get-Content lab\01_setup_hotelapp.sql | docker exec -i oracle-free sqlplus -s / as sysdba   # ~1 min
Get-Content lab\02_workload.sql       | docker exec -i oracle-free sqlplus -s / as sysdba
Get-Content lab\03_tracking_on.sql    | docker exec -i oracle-free sqlplus -s / as sysdba

# the app: 3 sessions in the background, 20 minutes
docker cp lab\04_run_app.sql oracle-free:/tmp/run_app.sql
1..3 | ForEach-Object { docker exec -d oracle-free bash -c "sqlplus -s / as sysdba @/tmp/run_app.sql" }
```

Every script starts with a comment line on purpose: Windows PowerShell 5.1 puts a BOM in front of piped text,
and SQL*Plus ignores the first line.

`DBA_INDEX_USAGE` is flushed about every 15 minutes, so ask the AI (or run `reference\check.sql`) 15 to 20 minutes
after the app started.

## Ask the AI

Give the chat `ai/copilot-instructions.md` (read-only, show SQL and result, findings and next steps, never guess numbers),
a saved SQLcl connection, and ask one plain sentence at a time:

1. Which indexes in HOTELAPP have never been used?
2. Can I just drop all of them?
3. Is any of these indexes just a duplicate of another one?
4. Which HOTELAPP tables look like nobody has touched them in a long time?
5. How much space do we get back, and what is a safe cleanup plan?

`ai/session/q1.md` to `q5.md` are my run: every SQL the AI sent through the MCP server, the result exactly as it came
back, and the AI's answer. The model was Claude Opus 5.5.

## My results

| Question | What came back |
|---|---|
| Never used? | 12 of 18 indexes with 0 accesses: 7 non-unique (50.1 MB), 5 primary keys (7.3 MB). The 4 busy ones ~255,000 accesses each |
| Drop them all? | No. PKs enforce keys, `INVOICES_BOOKING_IX` is the only index on FK `INVOICES.BOOKING_ID`, indexes created 34 minutes earlier |
| Duplicates? | `BOOKINGS_ROOM_IX (ROOM_ID)` is a prefix of `BOOKINGS_ROOM_CHECKIN_IX (ROOM_ID, CHECK_IN)`: 17,360 block changes, 0 reads |
| Old tables? | Newest rows 2020-05-10, 2021-03-14, 2022-01-30, 2022-09-30. `ROOMS` 0 logical reads, but parent of `BOOKINGS` |
| Space back? | ~52 MB of 205 MB. `CHANNEL_SYNC_LOG` is written by `RUN_APP`, so it stays |

Two things the AI got right that I'd want from a junior DBA too: "zero only means zero while tracking was on", and
"a low read count is no reason to drop a master table". Heat Map gave no rows at first, and after the AI checked the
newest rows, Heat Map showed the leftovers as full-scanned today. Looking for unused tables leaves footprints.

Your numbers will differ a little (the app picks random guests and rooms), the picture should be the same.

**Re-test from a fresh clone (2026-12-08, own container, same image, the steps above):** 13 of 18 indexes at 0 accesses
(one more primary key than in the video run), the four app indexes at ~298,000 accesses each, `BOOKINGS_ROOM_IX` with
21,552 block changes and 0 accesses, Heat Map again with no rows, the leftover tables only touched by setup and stats.
Note: `V$SEGMENT_STATISTICS` shows logical reads on `BOOKINGS_ROOM_IX` too. Those come from index maintenance during
inserts, not from queries; `DBA_INDEX_USAGE` is the place to ask "did any query use it?".

## Clean up

```powershell
Get-Content lab\09_tracking_off.sql | docker exec -i oracle-free sqlplus -s / as sysdba
Get-Content lab\99_cleanup.sql      | docker exec -i oracle-free sqlplus -s / as sysdba
docker exec oracle-free rm -f /tmp/run_app.sql
```

## Safety

- Lab only. Don't set underscore parameters on a real database.
- My lab connection is SYSTEM to keep it simple. Anywhere else, give the AI a monitoring user with only the grants it needs.
- Never drop on a short window: invisible first, a full business cycle, then drop. And have a way back (Data Pump export or a tested backup).
