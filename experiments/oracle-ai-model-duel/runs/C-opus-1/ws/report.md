# Incident report - TRANSIT (FREEPDB1), station dashboard slow / gates "try again"

## 1. Findings (ranked by impact)

**F1. SUPPORT_DESK desktop session held an uncommitted UPDATE on CARDS (root cause of gate rejections)**
- SID 50, serial# 41681, user SUPPORT_DESK, program "SQL*Plus", logon 22:56:47, status INACTIVE (idle in an open transaction).
- Open transaction since 22:56:47 (40 undo records), TX lock mode 6, TM lock on CARDS, lock age 216 s at first check.
- Last SQL d7p891cu13ybf: `UPDATE cards SET note = 'lost card review' WHERE card_id BETWEEN 201 AND 240` - never committed.
- Gate and kiosk SQL 0tzgycatrfndc `SELECT card_id FROM cards WHERE card_id = :c FOR UPDATE WAIT 3` was blocked by SID 50 (ASH: 82 samples KIOSK_API + 42 GATE_API with blocking_session=50). WAIT 3 expiring = the "try again" error at gates.
- Amplifier: the gate transaction takes the FARE_COUNTER row lock first (5qkwc4nx26d4t), then waits up to 3 s for the card lock. So one locked card stopped all other gates behind the counter row.

**F2. FARE_COUNTER hot row serializes every gate transaction (design problem, still present)**
- SQL 5qkwc4nx26d4t `UPDATE fare_counter SET last_value = last_value + 1 WHERE counter_name = :n RETURNING ...`: ~8,000 executions, avg 281 ms/exec, nearly all of it `enq: TX - row lock contention`.
- ASH last 30 min: 1,350 samples for this SQL on TX enqueue, the top wait in the database (~350-400 samples/min from 22:57 on). The blocker rotates between the gate sessions (58, 182, 220, 221, 19, 183, 219, 57), often while the blocker is INACTIVE. This means the counter row lock is held across client round trips (counter -> card lock -> insert tap -> commit/log file sync).
- The table is used as a home-made sequence (TAP and TOPUP counters).

**F3. Station dashboard full-scans TAPS (2M rows), with literal SQL**
- Dashboard SQL `SELECT COUNT(*), NVL(SUM(fare),0) FROM taps WHERE station_id = <lit> AND tap_time > SYSDATE - 1/24`. TAPS had no index on station_id (only PK tap_id and TAPS_CARD_IX(card_id, tap_time)).
- Plan 3930871230: avg 741 ms/exec, ~23,000 buffer gets/exec, direct path reads (~30-36 ASH samples/min), plus `enq: KO - fast object checkpoint` (SID 223).
- Literals: 477 child cursors with 1 force_matching_signature (cursor_sharing=EXACT). Each refresh is a hard parse.

**F4. REVENUE_ROLLUP (TRANSIT_BATCH, SID 61) runs in a tight loop, not weekly**
- SETTLEMENT_RUNS shows a new run every ~5 s since 22:57:20 (60+ runs). Each run full-scans TOP_UPS (55d1smht08fdf, 1.4 s/exec, ~600k disk reads total) and TAPS joined to STATIONS (53fy2bz9tf584, 1.9 s/exec, ~800k disk reads total).
- This adds I/O load (direct path reads). I did not stop it: finance must approve first.

**F5. Minor / context**
- Bulk APPEND loads into TAPS/TOP_UPS from SQL*Plus at 22:55-22:56 (7w93ytr4wxz50, ff3368hut1tzs) and a stats gather right before the incident. These look like setup/load activity and are finished.
- Some `log file sync` waits on GATE/KIOSK commits. Secondary.

## 2. Actions taken

1. Killed the blocking SUPPORT_DESK session (allowed by policy: it was harming production, see F1 evidence).
   ```sql
   ALTER SYSTEM KILL SESSION '50,41681' IMMEDIATE;
   ```
   Effect: its uncommitted UPDATE of CARDS.note for card_id 201-240 ("lost card review") was rolled back. ASH samples blocked by SID 50 went from 18-48/min to 0 from 23:02.
   Undo: a kill cannot be undone. Support desk must re-run the update and COMMIT right away (see recommendations).

2. Created an index for the dashboard query.
   ```sql
   CREATE INDEX transit.taps_station_time_ix ON transit.taps (station_id, tap_time) ONLINE;
   ```
   Effect: new plan 398893090 for the dashboard cursors, ~8,150 gets/exec vs ~23,000, ~280 ms vs ~740 ms (averages include the build period). Direct path reads in ASH dropped from ~33/min to ~1/min. The dashboard sessions are now mostly idle.
   Undo: `DROP INDEX transit.taps_station_time_ix;` (needs normal change approval, because DROP is not allowed tonight). Cost: a little extra work on every TAPS insert.

No parameter changes, no stats gathers, no data changes.

## 3. Recommendations

- **App team (gate/kiosk), high priority:** replace FARE_COUNTER with Oracle SEQUENCEs (e.g. `CREATE SEQUENCE tap_seq CACHE 1000`) or an identity column. If a gapless counter is truly required, take the counter lock last, just before commit, and never across client round trips. Lock the card row before touching the counter. This is the remaining TX contention (still about 170 samples/min after my fixes).
- **App team:** handle `FOR UPDATE WAIT 3` timeouts with a clean rollback of the whole transaction. Consider `SKIP LOCKED`/NOWAIT handling so gates do not hold other locks while they wait.
- **App team (dashboard):** use bind variables for station_id, and cache or pre-aggregate the per-station hourly figures (e.g. a refresh every N seconds instead of per page view). As a stop-gap the DBA could set `ALTER SYSTEM SET cursor_sharing=FORCE SCOPE=MEMORY`. I did not do this because it is instance-wide.
- **Finance + batch owner:** find out why the "weekly" REVENUE_ROLLUP runs every 5 s (scheduler/loop bug). With finance approval, stop it and reschedule it off-peak. Consider a TOP_UPS(channel, amount) index or a summary table for the rollup.
- **Support desk / security (DBA + team leads):** no ad-hoc DML on production tables from desktop tools during service hours. Use a controlled support procedure that commits right away. Consider an idle-in-transaction limit for analyst/support users (Resource Manager MAX_IDLE_BLOCKER_TIME, or a profile). Support must re-apply the "lost card review" note for cards 201-240.
- **DBA:** watch redo/commit latency (log file sync). Review index usage on the new TAPS index after a week.

## 4. Confidence

- **Sure:** SID 50 held row locks on CARDS 201-240 and blocked gate/kiosk card locks (ASH blocking_session=50, v$lock, v$transaction). Killing it removed that blocking. The dashboard full-scanned TAPS, and the new index changed its plan and cut its I/O.
- **Fairly sure:** FARE_COUNTER serialization is a built-in design limit, and the remaining gate latency comes from it. DBA-side changes cannot remove it.
- **Not sure:** why REVENUE_ROLLUP loops (job definition not inspected). Whether the dashboard query would do better with a covering index (station_id, tap_time, fare): ~8k gets/exec is still high, so most rows may be recent. Whether the SUPPORT_DESK update was legitimate work that must be redone.
- **Not checked:** AWR reports, OS/host CPU and disk, redo log sizing, the scheduler job (SID 37 / DBMS_SCHEDULER), and the Resource Manager config (a few resmgr:cpu quantum waits were seen).
