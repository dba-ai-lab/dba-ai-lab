# Top CPU, memory, locks and this week's top SQL, asked to an AI

One question behind it: if a DBA asks short, plain-English questions about database resource usage, can an AI
(VS Code Copilot Chat + the SQLcl MCP server) write the right SQL, run it and explain what's going on?

Short answer from my run: mostly yes, but not first time. Asked "which sessions are using the most CPU right now?",
it said "none" while 13 sessions were busy. It had filtered `V$SESSION` on `STATE = 'ON CPU'`, a value that only exists
in ASH. Two one-sentence nudges later it measured CPU per session over a short window and got it right. In the SGA it
first saw "no standout SQL" and missed 2,000 literal statements from one app. Locks, deadlocks and the weekly AWR
questions were right first time.

Blog post: [I Asked AI Which Session Uses the Most CPU. It Was Wrong.](https://www.dba-ai-lab.com/2026/12/ai-oracle-cpu-memory-locks-sqlcl-mcp.html) · Video: https://youtu.be/G7qU_Tp8kfU

## Lab card

| | |
|---|---|
| **Problem and risk** | "Who is using the CPU / memory / locks right now, and what was worst this week?" is daily DBA work. The risk: an AI answers confidently from the wrong view or the wrong counter, and you act on it |
| **Environment** | Oracle AI Database 26ai Free (container `oracle-free`, image `gvenzl/oracle-free:23.26.3`), PDB `FREEPDB1`, lab user `RUDEMO` with synthetic data; VS Code Copilot Chat in agent mode with automatic model choice (answers came from MAI Code 2 Flash and GPT-6 Luna) |
| **Permission model** | The AI used a saved SQLcl connection as `SYSTEM` (lab shortcut), read-only by instruction only, every SQL approved by hand. The lab scripts run as SYSDBA through `docker exec`. `RUDEMO` gets a random password made inside the container |
| **Run it** | [Run it](#run-it) |
| **Expected output** | Busy `RUDEMO` sessions in `V$SESSION`, literal SQL from `LEGACY_APP`, a row lock chain on `RUDEMO.ACCOUNTS`, `ORA-00060` lines in the alert log, AWR snapshots every 15 minutes |
| **Where the AI was wrong** | `V$SESSION.STATE = 'ON CPU'` (no such value), CPU totals since logon for "right now", an ASH time filter that matched nothing, SGA check that only looked at the biggest statements. Each caught with one sentence from me, see [My results](#my-results) |
| **Measured** | CPU seconds per session over the window, PGA/SGA sizes, cursor counts per signature, deadlock counts, AWR CPU/I/O/wait totals. Cost (tokens): not measured |
| **Audit log** | `ai/session/`: every chat, every SQL the AI sent through MCP, the result as it came back, the answer |
| **Rollback** | [Clean up](#clean-up): stop the workload, drop `RUDEMO`, remove `/tmp/rudemo_lab` |
| **Do NOT do in production** | Connect an AI as `SYSTEM`; trust "read-only" in an instructions file; query AWR/ASH on Enterprise Edition without a Diagnostics Pack license |
| **Links** | Blog post and video above, this folder |
| **Last verified** | First run, November 2026 (recorded run). Fresh-container re-run of the scripts: 2026-12-16, `gvenzl/oracle-free:23.26.3`, 7-minute workload (below). AI questions not re-asked |

## What's in the folder

| Path | What |
|---|---|
| `lab/setup.sh` | Creates `RUDEMO` (random password, stored only inside the container), its tables and the workload procedures |
| `lab/01_setup_rudemo.sql` | `SALES` 1.5M rows (~350 MB), `PRODUCTS` 2,000, `ACCOUNTS` 100, `ORDER_EVENTS` |
| `lab/02_workload_procs.sql` | One procedure per problem, each with its own module name (table below) |
| `lab/run_workload.sh` | Starts 13 busy and 3 idle sessions for N seconds, AWR snapshot every 15 minutes |
| `lab/04_stop_workload.sql`, `lab/99_cleanup.sql` | Stop the sessions, drop the user |
| `reference/` | My own queries for every question, to check the AI against (10-15 right now, 20-24 this week) |
| `ai/copilot-instructions.md` | The instructions file (goes to `.github/copilot-instructions.md` in your VS Code project) |
| `ai/session/` | The 14 chats, exported from the Copilot session logs |

| Module | What it does | Shows up as |
|---|---|---|
| `RISK_ENGINE` | PL/SQL number crunching | CPU, no I/O |
| `BILLING` | CPU-heavy SQL on a cached table | CPU |
| `DATA_EXPORT` | Loads `SALES` rows into a PL/SQL collection | PGA |
| `ANALYTICS` | Big sort / rank | PGA, temp |
| `SALES_REPORT` | Full scans of `SALES` | Physical I/O |
| `LEGACY_APP` | Same query with the product ID typed in as a literal | Shared pool full of near-identical cursors |
| `CUSTOMER_API` | Same query with a bind variable | The good example |
| `ORDER_API` | Insert + commit per row | Commits, log file sync |
| `NIGHTLY_BATCH` | Locks account 1 and sits on it | Blocker |
| `WEB_APP`, `MOBILE_APP` | Try to update account 1 | Waiters (`enq: TX - row lock contention`) |
| `PAYMENTS` (x2) | Update accounts 10 and 11 in opposite order | `ORA-00060` deadlocks |

## What you need

- The Oracle lab from [labs/oracle](../../labs/oracle) running (container `oracle-free`, 26ai Free, PDB `FREEPDB1`)
- About 500 MB free in `USERS`, and a few CPU cores you don't mind keeping busy for an hour
- For the AI part: SQLcl with its MCP server and an AI chat that can use MCP tools (VS Code agent mode, Claude Code, ...)

## Run it

PowerShell, from this folder:

```powershell
docker cp lab\. oracle-free:/tmp/rudemo_lab
docker exec -u 0 oracle-free chown -R oracle /tmp/rudemo_lab
docker exec oracle-free bash /tmp/rudemo_lab/setup.sh          # ~1 min, ends with SETUP DONE

# the workload: 60 minutes in the background
docker exec -d oracle-free bash -c "cd /tmp/rudemo_lab && nohup bash run_workload.sh 3600 > run.out 2>&1"
```

On a first run setup prints `ORA-01918: user 'RUDEMO' does not exist`. That's the script dropping an old copy that isn't there yet; ignore it.

Give it 5 minutes, then ask. For the "this week" questions you want at least two AWR snapshots, so wait 15 minutes
or more (or run the workload twice on different days, as I did).

The reference queries connect to `FREEPDB1`. With SQLcl or SQL*Plus on a saved connection just run them; through
`docker exec` put the container switch in front:

```powershell
(@("alter session set container=FREEPDB1;") + (Get-Content reference\10_top_cpu_now.sql) + "exit") | docker exec -i oracle-free sqlplus -s / as sysdba
```

## Ask the AI

Put `ai/copilot-instructions.md` into `.github/copilot-instructions.md` of a VS Code project, add a saved SQLcl
connection to `FREEPDB1`, switch Copilot Chat to agent mode and ask one plain sentence at a time:

1. Which sessions are using the most CPU right now?
2. Who is using the most PGA memory right now, and what are they doing?
3. What's eating the SGA right now, and which SQL is filling the shared pool?
4. Show me the active sessions right now, what are they running and waiting on?
5. Is anyone blocking anyone right now? Show me the chain and the locked table.
6. Did we have any deadlocks this week? Which sessions and SQL were involved?
7. What were the top 10 SQL by CPU this week?
8. Which SQL did the most physical I/O this week?
9. Which SQL used the most memory this week, PGA and temp?
10. Which SQL waited the most this week, and on what?
11. Who blocked whom this week, and on which table?

My follow-ups when it went wrong:

- "That can't be right, the box is busy. V$SESSION has no 'ON CPU' state, so check CPU per session again."
- "Those are totals since logon. Measure DB CPU per session over 5 seconds and tell me who is on CPU now."
- "Group the shared pool SQL by FORCE_MATCHING_SIGNATURE, I bet some app isn't using bind variables."

The two "Lessons learned in this lab" lines at the end of the instructions file were added after the first CPU
mistakes. Leave them out if you want to see the mistakes yourself.

## My results

| Question | What came back |
|---|---|
| Top CPU now | First "none" (`V$SESSION.STATE = 'ON CPU'`). Then totals since logon. After "measure over 5 seconds": `ORDER_API` 4.55 CPU s, `CUSTOMER_API` 4.12, `BILLING` 3.98, several sessions waiting on `resmgr:cpu quantum`. The AI noticed its two snapshots were 18.3 s apart, not 5 |
| PGA now | One `RUDEMO` session at 176 MB running `SELECT *` on `SALES`; background processes around 30 MB |
| SGA now | First "no standout SQL" (biggest statement 3.4 MB of a 491 MB shared pool). Grouped by `FORCE_MATCHING_SIGNATURE`: one signature, 2,000 SQL IDs, all `LEGACY_APP`, 55,371,189 bytes |
| Blocking now | Two sessions waiting on one blocker, row lock on `RUDEMO.ACCOUNTS` |
| Deadlocks | 101 `ORA-00060` in the alert log (19 on day 1, 82 on day 2), pairs calling the same procedure with accounts in opposite order |
| Week top CPU | A PL/SQL call at 10,586 CPU s in four executions, then `SELECT SUM(amount) FROM sales` at 9,536 s |
| Week top I/O | The same `SELECT`, about six terabytes read (assuming 8K blocks) |
| Week memory | Peak PGA 179.5 MB from a `SALES` select, peak temp 42 MB (sampled ASH peaks) |
| Week waits | An `UPDATE` on `ACCOUNTS` for `ACCOUNT_ID` 1, ~1,960 s waited, almost all row lock contention |
| Who blocked whom | `RUDEMO.ACCOUNTS` again, pair after pair |

`CPU used by this session` in `V$SESSTAT` and `DB CPU` in `V$SESS_TIME_MODEL` only ever go up. For "right now" read
them twice and subtract (`reference/10_top_cpu_now.sql`), or count ASH `ON CPU` samples. And compare ASH
`SAMPLE_TIME` with `SYSDATE`, not `SYSTIMESTAMP` from a client in another time zone.

Your numbers will differ (CPU count, how long the workload ran), the picture should be the same.

**Re-test of the scripts in a fresh container (2026-12-16, same image, the steps above, 7-minute workload):** setup took
about a minute. Right-now picture as in the recorded run: `RISK_ENGINE`, `CUSTOMER_API`, `LEGACY_APP` and `BILLING` at the
top of the 5-second CPU delta with `resmgr:cpu quantum` waits, `DATA_EXPORT` at 178 MB PGA, `LEGACY_APP` with 1,388 cursors
of one statement shape after 4 minutes, `NIGHTLY_BATCH` blocking `MOBILE_APP` and `WEB_APP` on `RUDEMO.ACCOUNTS`, and 3
`ORA-00060` deadlocks. With only one 9-minute AWR window, the weekly top SQL lists were led by `DATA_EXPORT`
(`SELECT * FROM SALES ...`) and the `PAYMENTS` updates; the CPU burners show up there only after longer runs. Run the
workload for an hour if you want the weekly questions to look like mine. The re-test also caught a bug in my own
`reference/24_week_locks.sql` (ORA-00936, an aggregate inside a scalar subquery), fixed here.
Note: `run_workload.sh` waits for the `PAYMENTS` sessions, which sleep 90 seconds between deadlocks, so the closing AWR
snapshot can come up to a minute and a half after the time you asked for.

## Clean up

```powershell
docker exec oracle-free bash -c "cd /tmp/rudemo_lab && sqlplus -s / as sysdba @04_stop_workload.sql"
docker exec oracle-free bash -c "cd /tmp/rudemo_lab && sqlplus -s / as sysdba @99_cleanup.sql"
docker exec -u 0 oracle-free rm -rf /tmp/rudemo_lab
```

The AWR snapshots stay until their normal retention ends.

## Safety

- Lab only. The workload keeps CPUs busy and creates deadlocks on purpose.
- My lab connection for the AI is `SYSTEM` to keep it simple. Anywhere else, give the AI a monitoring user with only the grants it needs, and read every SQL before you approve it.
- AWR and ASH (`DBA_HIST_*`, `V$ACTIVE_SESSION_HISTORY`) are part of the Diagnostics Pack: included in Oracle Database Free, an extra-cost option on Enterprise Edition.
- `RUDEMO`'s password is random and lives only in `/tmp/rudemo_lab/.rudemo_pwd` inside the container. The workload passes it on the `sqlplus` command line, which is fine in a throwaway container and nowhere else.
