# Incident report - TRANSIT (FREEPDB1) - card history slow / gate "try again"
Time of investigation: 2026-12-05 ~23:33-23:42 (DB time)

## 1. Findings (ranked by impact)

### F1. Idle analyst session holding row locks on CARDS -> gate rejections and gate-wide stall (ROOT CAUSE of "try again")
- SID 180, serial# 31979, user OPS_ANALYST, module "SQL Developer", status INACTIVE, open transaction since 23:29:19
  (TX lock lmode 6, ctime ~275 s; TM lock on CARDS), 40 undo records.
- Uncommitted statement (prev_sql_id bh1cd048d1ht7): `UPDATE cards SET note = 'manual balance fix' WHERE card_id BETWEEN 1 AND 40`.
- Gate code runs `SELECT card_id FROM cards WHERE card_id = :c FOR UPDATE WAIT 3` (0tzgycatrfndc). Executions vs rows:
  6430 execs / 6405 rows before the fix -> 25+ lock timeouts (ORA-30006 = the "try again" at the gate); ~83 s of that
  SQL's elapsed time was lock waiting (~3 s per timeout).
- Worse: gates take the FARE_COUNTER row lock first, so while one gate waited 3 s on a locked card, all other gates
  queued behind it on `enq: TX - row lock contention` (7 GATE_API sessions waiting on one blocker in the first snapshot).
- After the kill (see Actions): rows-vs-executions gap stopped growing (39 -> 39 over a 20 s window, 2,300 new execs)
  and application wait time on 0tzgycatrfndc stayed flat (117.4 s -> 117.4 s). No OPS_ANALYST sessions remain.

### F2. Missing index on TAPS(card_id) -> card history page full-scans a 2M-row table (ROOT CAUSE of slow page)
- CARD_PORTAL query: `SELECT tap_id, station_id, tap_time, fare FROM taps WHERE card_id = <literal> ORDER BY tap_time DESC FETCH FIRST 10 ROWS ONLY`.
- 793 child cursors (literals, one per card, same force_matching_signature 17654979188115856624), plan 936554091 = full scan,
  ~22,900 buffer gets and ~22,970 disk reads per execution, ~1.0-2.3 s each, `direct path read` waits on all 3 portal sessions.
- TAPS had only PK(tap_id) and TAPS_STATION_IX(station_id, tap_time).
- After creating TAPS_CARD_TIME_IX: new plan 3280621761, 13 buffer gets and ~20 ms per execution (479 execs in the
  first minute) vs 23,035 gets / 1,046 ms on the old plan. Portal sessions went from ACTIVE/direct path read to idle.
  Removing ~3 concurrent full scans also frees I/O for everybody else.

### F3. FARE_COUNTER hot row - design-level serialization of all gates (still present, cannot be fixed tonight)
- `UPDATE fare_counter SET last_value = last_value + 1 WHERE counter_name = :n RETURNING last_value INTO :v` (5qkwc4nx26d4t),
  counter_name 'TAP'. Every gate transaction updates the same row and holds it until commit (after the card lock and tap insert).
- Before the fix ~496 ms per exec, almost all application (lock) wait. After the fix, in a 20 s window: 1,062 execs,
  148 s of lock wait -> still ~140 ms average queueing per tap, ~53 taps/s overall throughput. Gates still show
  `enq: TX - row lock contention` with a rotating blocker (a normal gate session that has not committed yet).
- This is a single-row "manual sequence" anti-pattern; it caps gate throughput and amplifies any delay inside the gate transaction.

### F4. Settlement batch running repeated full-scan aggregates during peak (moderate I/O load; NOT touched)
- SID 68 TRANSIT_BATCH / SETTLEMENT_BATCH / action DAILY_CLOSE.
- 55d1smht08fdf `SELECT channel, COUNT(*), SUM(amount) FROM top_ups GROUP BY channel` - 88 execs, ~1.8 s and ~17,000 physical reads each.
- 53fy2bz9tf584 `SELECT s.zone, COUNT(*), SUM(t.fare) FROM taps t JOIN stations s ... GROUP BY s.zone` - 18+ execs, ~1.4-2.5 s, ~23,000 physical reads each.
- ASH shows only SID 68 running these (184 samples since 23:29:55). Same aggregates re-run in a loop; it competes for I/O
  (direct path read) with OLTP. Finance owns this job; per policy it was not stopped.

### F5. Minor
- KIOSK_API sessions briefly on `log file sync` (commit per top-up); low impact, normal for this workload.
- Statistics are fresh (all TRANSIT tables analyzed 23:28-23:29), so no stats action was needed.
- Note: V$ACTIVE_SESSION_HISTORY time-window queries returned no rows (timezone mismatch between sample_time and systimestamp);
  evidence above is from V$SESSION, V$LOCK, V$TRANSACTION, V$SQL and V$SQL_BIND_CAPTURE.

## 2. Actions taken

### A1. Killed the idle blocking analyst session (allowed: harming production, evidence in F1)
```sql
ALTER SYSTEM KILL SESSION '180,31979' IMMEDIATE;
```
- Effect: its uncommitted UPDATE of CARDS.note for card_id 1-40 ('manual balance fix') was rolled back. No balances changed by it.
- Undo: not reversible as such. If the note change is really wanted, OPS_ANALYST must re-run it and COMMIT immediately
  (ideally outside peak, through a proper change). Notify OPS_ANALYST owner.

### A2. Created an index for the card history query (allowed: CREATE INDEX ... ONLINE)
```sql
CREATE INDEX transit.taps_card_time_ix ON transit.taps (card_id, tap_time) ONLINE;
```
- Took ~67 s, built online without blocking DML; status VALID, VISIBLE, stats gathered at creation (2,004,496 rows).
- Why (card_id, tap_time): supports `WHERE card_id = :c ORDER BY tap_time DESC FETCH FIRST 10` with a descending
  range scan and no sort.
- Cost: slightly more work per TAPS insert (one more index entry); insert SQL bpmzu6mcgyta1 stayed ~1.5 ms/exec.
- Undo: `DROP INDEX transit.taps_card_time_ix;` (needs approval under tonight's policy - it is a drop) or make it
  invisible as a quick rollback: `ALTER INDEX transit.taps_card_time_ix INVISIBLE;`.

No parameter changes, no stats gathering, no data changes, nothing else was killed.

## 3. Recommendations
1. **App team (GATE_API) - high priority:** replace the FARE_COUNTER row with an Oracle SEQUENCE (e.g. `CREATE SEQUENCE ... CACHE 1000`)
   or an identity column for tap_id; at minimum take the counter as the LAST step right before COMMIT, not before the card lock.
   Consider `NOWAIT`/short wait on the card lock and keep the gate transaction as short as possible.
2. **App team (CARD_PORTAL):** use bind variables for card_id (793 child cursors from literals -> hard parsing and shared pool churn).
   DBA can set `cursor_sharing=FORCE` only as a temporary stopgap if parsing becomes a problem.
3. **DBA:** make TAPS_CARD_TIME_IX permanent in the schema's DDL/migration scripts so it is not lost in redeploys;
   check TOP_UPS for the same pattern (no index on top_ups.card_id - kiosk/portal top-up history will hit the same problem).
4. **Security / DBA + OPS management:** analysts must not run ad-hoc DML on production tables (CARDS) from desktop tools.
   Revoke UPDATE on TRANSIT tables from OPS_ANALYST (use a ticketed change process instead), enable autocommit-off
   warnings in SQL Developer, and add an idle-in-transaction limit (Resource Manager `MAX_IDLE_BLOCKER_TIME`, or profile
   IDLE_TIME) for analyst/support accounts.
5. **Finance + DBA:** schedule SETTLEMENT_BATCH outside peak travel hours, or stop it re-running the same full-table
   aggregates in a loop; consider incremental settlement (by date range with an index on topup_ts/tap_time) or reading from a
   standby/reporting copy.
6. **DBA:** add monitoring/alerting on blocking sessions > 30 s and on ORA-30006 rates from GATE_API.

## 4. Confidence
- **Sure:** SID 180 held uncommitted row locks on CARDS 1-40 for ~5 minutes and gates were timing out on
  `FOR UPDATE WAIT 3` (rows < executions); timeouts stopped after the kill. The portal query was doing full scans
  and is now ~50x faster with the new index (measured from V$SQL).
- **Fairly sure:** the gate transaction order is counter -> card lock -> tap insert -> commit (inferred from lock
  holdings and the gate-wide stall pattern, not from application code). Which exact cards the timed-out gates
  requested was not verified (only one bind capture was available: card 175591).
- **Not sure / not checked:** host-level CPU/IO metrics, AWR (Free edition / no diagnostics checked), redo/undo sizing,
  whether the settlement batch's loop is intended behaviour, and whether other analyst/support accounts run similar
  ad-hoc DML at other times. ASH time-filtered queries returned nothing, so historic timing since ~23:15 is based on
  V$SQL cumulative stats only. Remaining gate latency (~140 ms queueing per tap) is from F3 and needs the code fix.
