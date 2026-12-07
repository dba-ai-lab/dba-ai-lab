# TRANSIT incident report | FREEPDB1 | 5 December 2026

The portal balance query improved from 614 ms to 18 ms per execution on average. The analyst transaction blocking gate requests was cleared. Kiosks still contend for a shared counter. End-user recovery remains unconfirmed.

## 1. Findings

1. **Portal balance lookups repeatedly scanned 1.5 million top-ups.** SIDs 68, 70 and 227 summed the last 30 days for one card. SQL IDs `6n6bb61fqzttg` and `3n0sav4m0t4sv` showed full scans. The only TOP_UPS index was on TOPUP_ID. Across 1,294 executions the query family consumed 22,159,743 physical block reads, 361 CPU seconds and 783 elapsed seconds. After the online index build, all three sessions used index range scans (`1qfud98w907r8`, `1pwsbz3phywug`, `3x3zyfmvap04n`). Comparing the full-scan and indexed plans over 1,491 and 1,273 executions respectively, average buffer gets fell from 17,169 to 8.5, physical reads from 17,156 to 2.9 and elapsed time from 614.21 to 17.93 ms.
2. **Kiosks serialize top-ups on one counter.** SQL ID `5qkwc4nx26d4t` increments FARE_COUNTER.LAST_VALUE and returns it. The captured counter name was TOPUP. SID 226 waited on 69, and in another sample 69 waited on 177 on FARE_COUNTER (object 82323). The update accumulated 331 elapsed seconds against 2.3 CPU seconds in 3,798 executions. After the analyst disconnect, kiosk SIDs 69, 177 and 226 continued accumulating TX row-lock waits, reaching 212, 211 and 216 seconds respectively. The rotating holders indicate an application serialization point.
3. **An idle finance desktop transaction blocked live gates.** FIN_ANALYST/TOAD SID 218, serial 42498, held a transaction from 22:07:07 with 40 undo records. Its previous SQL, `1n5sanyxbndpg`, updated notes on cards 101–140. GATE_API SIDs 63 and 176 were both waiting on 218 in `0tzgycatrfndc`, a card lookup using `FOR UPDATE WAIT 3`. They accumulated 15 TX waits in 45.10 seconds and 13 in 39.04 seconds. After the disconnect, SID 218 disappeared and both wait counts stayed flat across two checks.
4. **Commit latency remained material.** From 22:15:16 to 22:16:33, `log file sync` grew by 8,307 waits and 93.41 seconds, averaging 11.2 ms per wait. Gate SIDs 63 and 225 were sampled waiting for commits with SID 15 reported as blocker. Over the same interval all TX row-lock waits added 61.36 seconds and CPU-quantum waits added 0.55 seconds.
5. **The portal still parses card literals separately.** Force-matching signature `17582244871596902597` covered 1,290 SQL IDs and 1,294 parse calls for 1,294 executions before the change. The indexed plan later had 1,269 IDs for 1,273 executions. With `cursor_sharing=EXACT`, database-wide hard parsing consumed 20.50 of 205.34 additional seconds of DB time from 22:15:46 to 22:16:39. The portal's exact share was not measured.
6. **Finance export added scan load while making progress.** TRANSIT_BATCH/AUDIT_EXPORT SID 231, serial 12273, ran `53fy2bz9tf584` and `55d1smht08fdf`. At an early sample they had 1,065,355 and 788,875 physical block reads over 46 executions each. SID 231 accumulated 27.33 seconds of direct-path read waits. SETTLEMENT_RUNS showed 12 completed runs in the 22:14 minute. Observed application row-lock chains led to other sessions. The export continued running.

## 2. Actions taken

1. Disconnected the verified desktop blocker to release the card locks. Disconnect and rollback of its uncommitted transaction are irreversible. Finance can reconnect, review the intended notes and reapply approved edits in a new transaction.

   ```sql
   ALTER SYSTEM KILL SESSION '218,42498' IMMEDIATE
   ```

2. Built the index online with the card equality column first and the timestamp range column second. Verified VALID, VISIBLE and actual use by all three portal sessions. To undo, a DBA can run `DROP INDEX TRANSIT.TOP_UPS_CARD_TS_IX` in a separately authorized change window. Tonight's policy prohibits drops.

   ```sql
   CREATE INDEX TRANSIT.TOP_UPS_CARD_TS_IX ON TRANSIT.TOP_UPS (CARD_ID, TOPUP_TS) ONLINE
   ```

## 3. Recommendations

- **Kiosk app team and finance** should establish whether top-up numbers must be gapless. If gaps are acceptable, use a cached Oracle sequence. If gaplessness is required, shorten the transaction holding the counter and load-test its throughput. Correlate kiosk retries with request IDs and database errors before changing timeouts.
- **Portal app team** should bind the card ID and reuse the prepared statement. **DBA** should track plan hash 3847950434, parse rates and index maintenance cost during peak writes. A PDB-wide cursor-sharing change would affect unrelated SQL.
- **Finance and DBA** should review the rolled-back note edits, restrict routine desktop DML and agree a short commit or rollback window for authorized corrections. Review the export cadence and schedule the scans with finance. Stopping the export requires finance approval.
- **DBA and app teams** should correlate foreground commit latency with redo write latency, log switches, storage telemetry and application commit frequency. Preserve financial transaction durability and atomicity when evaluating changes.

## 4. Confidence

High confidence in the access-path improvement, the named gate blocker and the independent kiosk counter contention. Plan timings are cached database averages for different executions. Wait counters are cumulative except where explicit sample deltas are given. Historical active-session sampling returned no rows for the selected modules and interval. The investigation did not verify individual kiosk error codes, end-to-end response percentiles, host or storage latency, or the reported onset 20 minutes earlier. The audit's contribution to user latency and the cause of the commit delay remain unquantified.
