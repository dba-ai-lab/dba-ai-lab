(Saved by the harness from the Opus sub-agent's final message.)

I worked the incident and made two changes. Blocked kiosk and gate sessions were the main cause of the "try again" errors, and full table scans from the top-up page were the main cause of the slowness. Both are fixed. One problem I could not fix within tonight's policy: all kiosks queue on a single counter row, so top-ups are still slower than they should be. That needs an app code change.

## 1. Findings (ranked by impact)

**F1: A FIN_ANALYST desktop session left a transaction open on CARDS, blocking gates and kiosks (fixed).**
- SID 199, serial 49010, user FIN_ANALYST, module TOAD, status INACTIVE. Ad-hoc `UPDATE cards SET note = 'refund check' WHERE card_id BETWEEN 101 AND 140` (SQL_ID 1n5sanyxbndpg), never committed. Transaction started 22:24:48; held ~232 s when first seen, ~5 min when killed.
- ASH (last 20 min): SID 199 blocking for 201 `enq: TX - row lock contention` samples from GATE_API and 53 from KIOSK_API, all on SQL_ID 0tzgycatrfndc `SELECT card_id FROM cards WHERE card_id = :c FOR UPDATE WAIT 3` -> 3 s wait then ORA-30006 ("try again").
- That statement had 275.8 s of application (lock) wait in total.

**F2: The top-up page fully scanned TOP_UPS for every request (fixed).**
- TOPUP_PORTAL: `SELECT NVL(SUM(amount),0) FROM top_ups WHERE card_id = <literal> AND topup_ts > SYSDATE - 30`. 1.5M rows, 17,289 blocks, no index on CARD_ID.
- Plan 2272884987 TABLE ACCESS FULL, ~17,200 gets and ~17,150 disk reads per execution.
- 1,149 cursors for 1,152 executions (literals, hard parse each call); 821 s elapsed, avg 0.71 s, up to 4 s; 19.7M disk reads.
- Top ASH consumer (428 ON CPU, 114 direct path read, 82 enq: KO - fast object checkpoint, some latch: shared pool). cpu_count = 2, resmgr:cpu quantum waits.
- After the fix: plan 3847950434, ~0.0185 s and 8 gets per execution vs 1.14 s and 17,201 gets (~60x).

**F3: All kiosks queue on one counter row in FARE_COUNTER (still open, needs an app change).**
- KIOSK_API `UPDATE fare_counter SET last_value = last_value + 1 WHERE counter_name = :n RETURNING ...` (5qkwc4nx26d4t) on the 'TOPUP' row, then INSERT top_ups (aat7pfpsp2uha), then commit. Holder SID 70 INACTIVE while 225 and 227 waited.
- 378 ASH samples of TX row lock on KIOSK_API; kiosks block each other in turn; 460 s application wait over 5,901 executions; ~0.08-0.1 s per single-row update. Still 60 samples in the last minute.

**F4: AUDIT_EXPORT appears to be looping (not touched, needs finance approval).**
- SID 232 serial 24609, TRANSIT_BATCH, MONTHLY_EXPORT. Repeats full scans of TAPS+STATIONS (53fy2bz9tf584, ~2.4 s) and TOP_UPS by channel (55d1smht08fdf, ~1.1-1.5 s).
- 65 AUDIT_EXPORT rows in SETTLEMENT_RUNS between 22:25:23 and 22:32:00. Secondary load, not a blocker. Not stopped per policy.

**F5 (minor): GATE_API `log file sync` (286 samples).** Expected with a commit per tap, worse under CPU pressure.

## 2. Actions taken

1. `ALTER SYSTEM KILL SESSION '199,49010' IMMEDIATE;` - idle with open transaction, blocking gates and kiosks. Verified rollback (no card 101-140 has note 'refund check') and no session blocked by 199 afterwards. Undo: not possible; analyst re-runs and commits if still needed.
2. `CREATE INDEX transit.top_ups_card_ts_ix ON transit.top_ups (card_id, topup_ts) ONLINE;` - 39 s, VALID, stats gathered automatically (1,504,184 rows), used at once. Undo: `DROP INDEX transit.top_ups_card_ts_ix;` (needs approval).

No parameter changes, no statistics gathered.

## 3. Recommendations
- App team (kiosk, F3, high): sequence (CACHE 1000) or identity for TOPUP_ID; or commit the counter in its own short transaction.
- App team (portal): bind variables; stopgap cursor_sharing=FORCE at session/service level considered, not done.
- App team (gate/kiosk): alert on ORA-30006; question the explicit FOR UPDATE before UPDATE cards.
- Finance + batch owner (F4): confirm whether AUDIT_EXPORT should repeat every few seconds; likely a loop bug.
- DBA + security (F1): no ad-hoc DML by analysts as schema owner, read-only access or replica, autocommit/warnings in tools, idle limits for desktop users, monitoring for idle open transactions > ~60 s.
- DBA: capacity check (2 CPUs saturated, resmgr:cpu quantum).

## 4. Confidence
- Sure: F1 caused the timeouts and is resolved; F2 was the main CPU/I/O load and the index fixed it; F3 still causes kiosk waits.
- Fairly sure: AUDIT_EXPORT is looping.
- Not checked: alert log, client-side ORA-30006 counts, redo sizing, tablespace/undo, earlier OPS_ANALYST/SUPPORT_DESK sessions; post-fix effect checked for only about one minute.
