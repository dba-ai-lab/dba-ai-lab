# AWR analysis with AI: from "take a snapshot" to a before/after comparison

One question behind it: if a DBA types short, plain-English sentences, can an AI (an MCP client + the SQLcl MCP server)
take AWR snapshots, read the AWR_PDB views, run ADDM, find the SQL the report hides, apply a fix and compare before and after?

Short answer from my run: yes, and it noticed things I would have missed (the automatic snapshot that fired before
its own, 104 literal-SQL copies that were each too small for the top list). But it is not magic. One query failed
with `ORA-00904` and was rewritten, the benefit of the sequence change was never shown by AWR, and after the fix the
database was still overloaded: the queue just moved to the next bottleneck.

Blog post: [I Asked AI to Read My AWR Report. It Found SQL the Report Was Hiding.](https://www.dba-ai-lab.com/2026/12/i-asked-ai-to-read-my-awr-report-it.html) · Video: https://youtu.be/LU9-mFICaaw

## Lab card

| | |
|---|---|
| **Problem and risk** | "Users say the app is slow, what does AWR say?" is daily DBA work. The risk: an AI reads only what it queried, so it can miss SQL that AWR splits into many small statements, run DDL on the strength of its own estimate, or declare victory from one number |
| **Environment** | Oracle AI Database 26ai Free 23.26.3.0.0, container `oracle-free`, PDB `FREEPDB1`, 2 CPUs, lab user `AWRDEMO` with synthetic data (1,000,000 `ORDERS`, 50,000 `CUSTOMERS`); AI: an LLM through an MCP client (model tag redacted in the logs) |
| **Permission model** | The AI used a saved SQLcl connection as `SYSTEM` (lab shortcut). In the recorded run `tools/mcp_client.js` sent each call directly, so there was no approval dialog; only two statements changed structures (index, sequence). The lab scripts run as SYSDBA through `docker exec`. `AWRDEMO` gets a random password made inside the container |
| **Run it** | [Run it](#run-it) |
| **Expected output** | An AWR window with far more DB time than CPU (average active sessions above CPU count), row lock waits on `ORDERS`, `resmgr:cpu quantum` waits, one SQL shape spread over about a hundred SQL IDs, and after the fixes no full scans on `ORDERS` and 2 SQL IDs instead of 105 for the report query. Details in [My results](#my-results) |
| **Where the AI was wrong** | The first ADDM findings query failed with `ORA-00904` (it guessed a column), rewritten in the same chat. Its time-model query for sequence statistics returned no rows, so the `AUDIT_SEQ` cache change is not backed by a measurement. The savings it predicted ("removes ~2,200 s", "a few hundred MB in SYSAUX") are estimates, not measurements. See [My results](#my-results) |
| **Measured** | DB time, DB CPU, average active sessions, wait events, SQL elapsed time, segment scans, executions per statement, tool-call time in ms (in `ai/session/`). Cost (tokens): not measured |
| **Audit log** | `ai/session/`: every MCP call, the result as it came back, and the answer shown in the video. The calls and results are real SQLcl MCP traffic recorded by `tools/mcp_client.js`; the chat answers were written from those results for the video. See [`ai/README.md`](ai/README.md). SQLcl also logs every call itself in `SYSTEM.DBTOOLS$MCP_LOG` |
| **Rollback** | [Clean up](#clean-up). The DBA fixes have their own rollback: `lab/06_dba_fixes_rollback.sql` |
| **Do NOT do in production** | Connect an AI as `SYSTEM`; use AWR, ASH or ADDM without a Diagnostics Pack license (extra-cost option on Enterprise Edition); create an index or change a sequence because an AI said so, without testing on a copy; change AWR interval and retention without checking `SYSAUX` space |
| **Links** | Blog post and video above, this folder |
| **Last verified** | First run, 24-25 November 2026 (recorded run). The lab scripts in this folder were adapted from the ones I ran (random password, run script); fresh-clone re-run: pending |

## What's in the folder

| Path | What |
|---|---|
| `lab/setup.sh` | Creates `AWRDEMO` (random password, stored only inside the container), its tables and the workload procedures |
| `lab/01_setup_awrdemo.sql` | `ORDERS` 1,000,000 rows without an index on `CUSTOMER_ID`, `CUSTOMERS` 50,000, `AUDIT_LOG`, sequence `AUDIT_SEQ` with cache 20 |
| `lab/02_workload_procs.sql` | The problem versions of the workload procedures (table below) |
| `lab/run_workload.sh` | Runs 7 sessions for N seconds (default 600 = 10 min) |
| `lab/05_dev_fixes.sql` | The developers' fixes: bind variables, short transaction |
| `lab/06_dba_fixes.sql`, `06_dba_fixes_rollback.sql` | The DBA's fixes (index `ONLINE`, sequence cache 1000) and their undo |
| `lab/07_revert_problems.sql` | Puts the problems back for another "before" run |
| `lab/99_cleanup.sql` | Drops `AWRDEMO`, resets the AWR settings to 60 minutes / 8 days |
| `reference/` | My own DBA queries, to check the AI against (taken from the SQL that worked in the AI session) |
| `tools/mcp_client.js` | The small MCP stdio client that made the calls (`node tools/mcp_client.js steps.json out.json`) |
| `ai/session/` | The 15 chats: prompt, MCP calls, raw results, the answer shown in the video |

| Module | What it does | Shows up as |
|---|---|---|
| `SALES_REPORT` | Query with the customer ID typed in as a literal, on a table with no index on that column | Hard parses, many SQL IDs, full scans, `direct path read` |
| `ORDER_API` | Insert + commit per row, with a sequence | Commits, log file sync |
| `NIGHTLY_BATCH` | Updates order 1 and sleeps with the transaction open | Blocker |
| `WEB_APP` | Tries to update order 1 | Waiter (`enq: TX - row lock contention`) |
| `CUSTOMER_API` | Primary key lookup with a bind variable | The good example |

## What you need

- The Oracle lab from [labs/oracle](../../labs/oracle) running (container `oracle-free`, 26ai Free, PDB `FREEPDB1`)
- About 500 MB free in `USERS`, and 2 CPU cores you don't mind keeping busy
- For the AI part: SQLcl 26.x with its MCP server (`sql -mcp`) and a saved connection to `FREEPDB1`, plus an AI chat that can use MCP tools (VS Code agent mode, Claude Code, ...). Or Node.js to replay calls with `tools/mcp_client.js`
- `awr_pdb_autoflush_enabled = TRUE` (it was in my run; check with `reference/01_awr_settings.sql`)

## Run it

PowerShell, from this folder:

```powershell
docker cp lab\. oracle-free:/tmp/awrdemo_lab
docker exec -u 0 oracle-free chown -R oracle /tmp/awrdemo_lab
docker exec oracle-free bash /tmp/awrdemo_lab/setup.sh          # about 1-2 min, ends with SETUP DONE
```

On a first run setup prints `ORA-01918: user 'AWRDEMO' does not exist`. That's the script dropping an old copy that isn't there yet; ignore it.

**1. Run the problem workload (10 minutes) and take snapshots around it.** The AWR snapshot is a one-liner; the AI can take it for you too (prompt 3 and 6):

```powershell
$snap = 'printf ''alter session set container=FREEPDB1;\nexec dbms_workload_repository.create_snapshot\nselect max(snap_id) from awr_pdb_snapshot;\n'' | sqlplus -s / as sysdba'
docker exec oracle-free bash -c $snap                           # begin snapshot
docker exec -d oracle-free bash -c "cd /tmp/awrdemo_lab && nohup bash run_workload.sh 600 > run.out 2>&1"
# wait 10 minutes (run.out says DONE), then:
docker exec oracle-free bash -c $snap                           # end snapshot
```

If the automatic snapshot fires in between, the manual one is just another snapshot: pick the window with `reference/02_snapshots.sql` (that is what happened in my run, see chat 06).

**2. Ask the AI** (next section) or run the reference queries yourself (change the snapshot ids).

**3. Apply the fixes.** The developers' fix, then the DBA's fix:

```powershell
docker exec oracle-free bash -c "cd /tmp/awrdemo_lab && sqlplus -s / as sysdba @05_dev_fixes.sql"
docker exec oracle-free bash -c "cd /tmp/awrdemo_lab && sqlplus -s / as sysdba @06_dba_fixes.sql"
```

**4. Run the workload again** (same two snapshots around it) and compare with `reference/16_compare_before_after.sql`.

To get back to the "before" state for another round: `sqlplus -s / as sysdba @07_revert_problems.sql` in the same way.

The reference queries connect to `FREEPDB1`. With SQLcl or SQL*Plus on a saved connection (as `SYSTEM`) just run them.

## Ask the AI

Add a saved SQLcl connection to `FREEPDB1`, start the SQLcl MCP server in your AI client and ask one plain sentence at a
time. These are the 15 prompts exactly as I typed them:

1. is AWR ready on this db?
2. hourly is too coarse, make it 15 min and keep 30 days
3. users say the order app is slow right now, take a snapshot
4. what are the active sessions waiting on right now?
5. who is blocking who?
6. take another snapshot and get me the AWR report for this window
7. ok analyze it, what's going on?
8. which sql is the worst?
9. i don't see the sales report sql there, why?
10. run ADDM for the same snapshots
11. what should we fix first?
12. go ahead with the index and the sequence, i'll send the rest to the devs
13. devs deployed the fix, get me the AWR for 00:15 to 00:27 tonight
14. compare it with the incident window
15. show me everything you ran on the db tonight

I also typed four short helper prompts (which databases, connect, "and the last 5 minutes from ASH?",
"which tables are hit hardest?"); they are in the matching chat files. Prompt 2 changes the AWR settings of the PDB
(`99_cleanup.sql` puts them back).

## My results

Numbers are exactly as the queries returned them (`ai/session/`). My AWR window also contained the load of the other
lab on the same database ([oracle-db-resource-usage](../oracle-db-resource-usage), `RUDEMO` jobs). With only the
`AWRDEMO` sessions on your box your totals will be smaller; the picture should be the same.

| Question | What came back |
|---|---|
| AWR ready? | `control_management_pack_access` = `DIAGNOSTIC+TUNING`, `statistics_level` = `TYPICAL`, `awr_pdb_autoflush_enabled` = `TRUE`. Interval 1 hour, retention 8 days, 127 snapshots |
| New settings | Interval `+00 00:15:00`, retention `+30 00:00:00`. The call printed `ORA-17273: Could not commit with auto-commit enabled`; the following query showed the new values, so the change was in |
| Manual snapshot | Snapshot 128, ended at 23:45:22 |
| Live sessions | 22 active user sessions: 10 on `resmgr:cpu quantum`, 3 on `enq: TX - row lock contention`, 5 on CPU, 4 idle in `PL/SQL lock timer` (the lock holders) |
| ASH, last 5 min | ON CPU 41.8%, `resmgr:cpu quantum` 31.3%, `enq: TX - row lock contention` 17.1%, `direct path read` 6.5% |
| Blocking | `NIGHTLY_BATCH` SID 219 blocks `WEB_APP` 18 and `MOBILE_APP` 224 on `ACCOUNTS`; `NIGHTLY_BATCH` SID 54 blocks `WEB_APP` 45 on `ORDERS` |
| Snapshots / report | The automatic snapshot 129 fired at 00:00:10, the manual one became 130 (2.4 min). The AI used 128 to 129 (14.8 min) and saved the HTML report |
| Load | 14.8 min elapsed, DB time 211.2 min, DB CPU 25.4 min, average active sessions 14.27 on 2 CPUs |
| Top waits | `resmgr:cpu quantum` 4,073 s (112.4 ms avg), `enq: TX - row lock contention` 2,215 s (4,335.1 ms avg), `direct path read` 772 s (6.8 ms), `log file switch (checkpoint incomplete)` 60 s |
| Worst SQL | `50rt10yn27jkq` (`WEB_APP` update): 1,892 s elapsed, 1,783 s application wait, 9 s CPU, 30,883 executions |
| Hidden SQL | `SALES_REPORT`: 104 SQL IDs for one signature, 1,040 s; `LEGACY_APP` (from the other lab): 52, 530 s |
| Segments | `AWRDEMO.ORDERS`: 252 full scans, 6,487,421 direct reads, 46 row lock waits; `RUDEMO.SALES` 157 scans; `RUDEMO.ACCOUNTS` 483 row lock waits |
| ADDM | Top SQL 42.6%, CPU throttled by Resource Manager 28.4%, row lock waits 15.4%, PL/SQL 8%, segment I/O 5.6% (share of the findings' impact) |
| Fixes | `ORDERS_CUSTOMER_IX` created `ONLINE` (84,135 ms), VALID, 1,000,000 rows; `AUDIT_SEQ` cache 20 to 1000 |
| After window | Snapshots 131 to 132, 00:14:16 to 00:27:03 (12.8 min) |
| Before vs after, load | Average active sessions 14.27 to 15.14, DB time 211.2 to 193.5 min, DB CPU 25.4 to 19.8 min, hard parse 111 s to 94 s |
| Before vs after, waits | `enq: TX - row lock contention` 2,215 to 1,414 s, `direct path read` 772 to 319 s, `resmgr:cpu quantum` 4,073 to 5,099 s (up), `log file switch (checkpoint incomplete)` 60 to 43 s |
| Before vs after, per app | `ORDERS` full scans 252 to 0, direct reads 6,487,421 to 0, lock waits 46 to 8; `SALES_REPORT` SQL IDs 105 to 2, 120,445 executions at 8.99 ms after the fix (none captured before); `ORDER_API` 3.97 to 5.29 ms per execution |
| Audit log | `DBTOOLS$MCP_LOG`: 58 calls (44 `sql_run`, 11 `connect`, 3 `sqlcl_run`), each statement carries a `/* LLM in use is <model> */` comment |

What I take from it: the database as a whole was still overloaded after the fix (about 15 active sessions on 2 CPUs).
The things I fixed went down, the CPU queue went up. Remove one bottleneck and the queue moves to the next one.
The AI only knows what it queried: you still own the method.

## Clean up

```powershell
docker exec oracle-free bash -c "cd /tmp/awrdemo_lab && sqlplus -s / as sysdba @99_cleanup.sql"
docker exec -u 0 oracle-free rm -rf /tmp/awrdemo_lab
```

`99_cleanup.sql` drops `AWRDEMO` and sets the AWR settings back to 60 minutes / 8 days. The AWR snapshots stay until their
normal retention ends. The ADDM task `ADDM_INCIDENT_128_129` (if you ran it) can be removed with `exec dbms_addm.delete('ADDM_INCIDENT_128_129')`.

## Safety

- Lab only. The workload keeps both CPUs busy and holds row locks on purpose.
- My lab connection for the AI is `SYSTEM` to keep it simple. Anywhere else, give the AI a read-only monitoring user, use a separate privileged connection only for changes you approved, read every DDL before you allow it and ask for the rollback first.
- AWR, ASH and ADDM (`AWR_PDB_*`, `DBA_HIST_*`, `V$ACTIVE_SESSION_HISTORY`, `DBA_ADVISOR_*`) are part of the Diagnostics Pack: included in Oracle Database Free, an extra-cost option on Enterprise Edition.
- `AWRDEMO`'s password is random and lives only in `/tmp/awrdemo_lab/.awrdemo_pwd` (mode 600) inside the container. The workload passes it on the `sqlplus` command line, which is fine in a throwaway container and nowhere else.
