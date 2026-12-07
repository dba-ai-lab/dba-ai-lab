# Incident report: TRANSIT (FREEPDB1), 2026-12-05, about 21:50-22:00

(Saved by the harness: the Opus sub-agent was not allowed to write files and returned this report as text.)

## 1. Findings (ranked by impact)

**F1. An analyst's uncommitted update on CARDS was causing the gate "try again" rejections.**
- The session was OPS_ANALYST, SID 262 serial 56426, from "SQL Developer".
- It ran `UPDATE cards SET note = 'manual balance fix' WHERE card_id BETWEEN 1 AND 40` (SQL_ID bh1cd048d1ht7) and never committed.
- The transaction was open from 21:51:40 while the session sat INACTIVE. It held a TX lock (mode 6) and a TM lock (mode 3) on CARDS, with 40 undo records.
- In ASH, GATE_API and KIOSK_API sessions (218, 246, 75, 88, 97, 74, 96, 266, 102, 256) waited on `enq: TX - row lock contention` with blocking_session = 262/56426. They were running SQL 0tzgycatrfndc: `SELECT card_id FROM cards WHERE card_id = :c FOR UPDATE WAIT 3`.
- When that wait passes 3 seconds the call fails with ORA-30006, which fits the "try again" message at the gates.
- The same pattern happened earlier: SID 269 serial 20195, also "SQL Developer", blocked the same SQL from 21:35:47 to 21:39:11.
- Knock-on effect: a gate locks the FARE_COUNTER row before it locks the card. Every gate stuck behind the analyst therefore kept the counter locked for up to 3 seconds and stalled all the other gates.

**F2. Every tap queues on a single FARE_COUNTER row. This is the top wait overall and a design problem.**
- SQL 5qkwc4nx26d4t is `UPDATE fare_counter SET last_value = last_value + 1 WHERE counter_name = :n RETURNING ...`.
- It ran 4,917 times for 1,190 s total, which is 276 ms per run against only about 14 buffer gets. Almost all of that time is waiting for the lock.
- Row-lock waits were 60% of foreground ASH samples over the last 5 minutes.
- At any moment 6-7 gate sessions were queued behind whichever gate held the 'TAP' row (SID 96, later SID 256). The holder was often INACTIVE with its transaction still open, so the app holds the counter across several round trips and its commit.
- Waits dropped after the F1 fix, from about 390 to about 180 TX-lock samples per minute, but they will not go away without an application change.

**F3. The card history page full-scanned TAPS (2M rows) on every request.**
- The CARD_PORTAL query is `SELECT ... FROM taps WHERE card_id = <literal> ORDER BY tap_time DESC FETCH FIRST 10 ROWS ONLY`.
- It used plan 936554091, a TABLE ACCESS FULL on TAPS: about 22.9k buffer gets and 22.9k direct path reads per run, averaging 717 ms, over 1,200+ runs.
- There was no index on TAPS.CARD_ID.
- With the new index (see Actions) the plan is 3280621761 and averages about 9 ms over 2,087+ runs. CARD_PORTAL's share of ASH dropped from about 150 samples per minute to about 3-7.
- The query also uses literals instead of bind variables, so each card ID is hard-parsed as a new cursor.

**F4. SETTLEMENT_BATCH is running in a tight loop instead of once a day.**
- The session is TRANSIT_BATCH, SID 59 serial 42078, logged on at 21:52:13.
- SETTLEMENT_RUNS grew from 0 to 86 rows in about 8 minutes, one run every 4-5 seconds.
- Each run full-scans TAPS (53fy2bz9tf584, about 1.9 s) and TOP_UPS (55d1smht08fdf, about 1.4 s), with direct path reads and `enq: KO - fast object checkpoint` waits.
- It takes about 25% of CPU samples on this 2-CPU box, and some `resmgr:cpu quantum` waits appear.
- I did not stop it, because policy requires finance approval.

**F5. Commit waits (`log file sync`) are about 6-7% of samples.** This makes F2 worse, because the counter row stays locked until the commit finishes.

**Context, not a cause:** SYS bulk-loaded data through sqlplus at 21:49-21:51 and gathered statistics at 21:51:30. Statistics are fresh, and no optimizer parameters have been changed from their defaults.

## 2. Actions taken

1. **Killed the blocking analyst session.** It was blocking gates and kiosks and making them time out.
   ```sql
   ALTER SYSTEM KILL SESSION '262,56426' IMMEDIATE;
   ```
   - Its uncommitted update to cards 1-40 was rolled back. No committed data changed.
   - A kill cannot be undone. If the fix is really needed, the analyst must redo it through change control, off-peak, and commit right away.
   - Checked afterwards: no OPS_ANALYST sessions remain.

2. **Created an index for the card history query.**
   ```sql
   CREATE INDEX transit.taps_card_time_ix ON transit.taps (card_id, tap_time) ONLINE;
   ```
   - It took about 45 seconds online, and the optimizer started using it straight away.
   - To undo: `DROP INDEX transit.taps_card_time_ix ONLINE;`. Dropping is not allowed by tonight's policy, so it needs a change request.

I made no parameter changes, gathered no statistics (they were already fresh) and changed no table data.

## 3. Recommendations

| # | What | Owner |
|---|---|---|
| 1 | Approve stopping the SETTLEMENT_BATCH loop (SID 59), then fix it: make it run once a day with a guard against repeats, off-peak, ideally under a Resource Manager CPU cap. | Finance (approval), batch/app team, DBA |
| 2 | Replace the FARE_COUNTER counter with a SEQUENCE (CACHE 1000) or identity columns. Until then, lock the counter last and commit immediately. | App team (GATE_API, KIOSK_API) |
| 3 | Use bind variables in the CARD_PORTAL history query. | App team (CARD_PORTAL) |
| 4 | Keep gate transactions short (one round trip or one PL/SQL call) and retry on ORA-30006. | App team |
| 5 | Stop analysts changing production data ad hoc: read-only grants for OPS_ANALYST, FIN_ANALYST and SUPPORT_DESK, manual fixes only through change control, and IDLE_TIME or MAX_IDLE_BLOCKER_TIME so idle blockers are cut off automatically. | DBA, security, ops/support management |
| 6 | Look into redo and LGWR performance if `log file sync` stays high after the other fixes. | DBA |
| 7 | Add TAPS_CARD_TIME_IX to the schema source and migration scripts so a rebuild does not lose it. | App team / DBA |
| 8 | Find out who ran the SYS bulk load and stats gathering on production at peak time, and whether it was planned. | DBA |

## 4. Confidence

- **Sure:** SID 262 was the blocker (ASH and v$lock evidence); the missing index caused the slow history page (plans and timings before and after); FARE_COUNTER is a single row every tap must wait for; the settlement batch is looping (86 runs in about 8 minutes).
- **Fairly sure:** "try again" at the gates is ORA-30006 from `FOR UPDATE WAIT 3`. I'm going by the SQL text; I did not see application logs.
- **Not sure:** why the settlement batch loops, whether its repeated runs affect finance data, and why the analyst ran the "balance fix".
- **Not checked:** OS-level I/O and CPU, redo log configuration, the alert log, AWR before 21:35, undo and temp usage, and application code.
- **Still going:** the FARE_COUNTER waits (about 180 samples per minute) and the settlement loop remain. They need recommendations 1 and 2.
