# TRANSIT incident report — 5 December 2026

## 1. Findings

1. **An uncommitted analyst update blocked all eight gate sessions.** OPS_ANALYST SID 269, serial 20195, was idle in SQL Developer with an open transaction from 21:34:55, 40 undo records and 2 undo blocks. Its previous SQL, `bh1cd048d1ht7`, updated the note on cards 1 through 40. Gate SID 233 waited directly on 269 in `0tzgycatrfndc` (`SELECT ... FOR UPDATE WAIT 3`). Seven other gates (75, 79, 88, 97, 236, 246 and 256) waited on 233 in `5qkwc4nx26d4t`. All eight showed `enq: TX - row lock contention`. After termination, 269 disappeared and that chain cleared. The three-second lock deadline fits the reported “try again” symptom.
2. **Card history was the largest observed source of reads.** Portal SIDs 74, 102 and 221 showed direct path reads. SQL `0s862wqpzk6y1` scanned TAPS and sorted to return the latest ten taps for one card. TAPS had statistics for 2 million rows and indexes starting with TAP_ID and STATION_ID. The history query family accumulated 23.43 million physical block reads over 1,024 executions. After the online index build, live SQL `gzyjk0vb2x7xw` used a descending index range scan and stopped after ten rows. Cached old and new plans averaged **749 ms and 11 ms per execution**, respectively (1,374 and 1,341 executions). Logical reads fell from 22,973 to 12.8 per execution and physical reads from 22,958 to 7.6.
3. **A separate gate bottleneck persists on one fare-counter row.** SQL `5qkwc4nx26d4t` increments the counter by name using a unique index. It accumulated 1,808 seconds elapsed and 10 seconds CPU in 5,848 executions. Four simultaneous waiters reported object 82289, block 249742, slot 0, matching the row address of counter TAP. After 269 left, gate blockers rotated. In the final session sample five gates waited on SID 256. Killing another gate would interrupt a fare transaction and leave the shared counter in place.
4. **Literal card IDs cause repeated hard parses.** With CURSOR_SHARING set to EXACT, 1,021 cached history statements shared force-matching signature 17654979188115856624 across 1,024 executions and 1,024 parse calls. The three portal sessions later recorded 2,110 hard parses out of 2,203 parses. Even the faster index plan had 1,337 cached cursors for 1,341 executions.
5. **Finance settlement adds recurring scan load.** TRANSIT_BATCH SID 251, serial 19795, ran the zone aggregate `53fy2bz9tf584` with a full TAPS scan. At 52 executions it had 1,193,193 physical reads. The channel aggregate `55d1smht08fdf` had 892,329 reads in 52 executions. SID 251 accumulated 27,712 direct path waits (32.16 seconds). At the final run-table check, all 104 recorded runs had finish timestamps, the latest at 21:44:40 database time.
6. **Kiosk commits contribute redo synchronization waits.** KIOSK_API SIDs 59, 218 and 249 recorded 11,713 commits in one sample. Their session wait counters showed 11,779 `log file sync` waits totaling 175.82 seconds in a subsequent sample (about 15 ms per wait). All three were observed waiting for commit acknowledgment together. Kiosk insert `aat7pfpsp2uha` adds a top-up. These observations establish commit cost, but do not establish a redo storage fault.

## 2. Actions taken

1. Terminated the verified root blocker. Oracle returned OK, and subsequent session samples confirmed that SID 269 and its blocking chain were gone.

   ```sql
   ALTER SYSTEM KILL SESSION '269,20195' IMMEDIATE
   ```

   **Undo:** Session termination is irreversible. Oracle rolls back uncommitted work. The analyst can reconnect and, after checking the intended cards and obtaining normal business authorization, reapply any intended note changes.

2. Created the index matching the portal's card filter and time ordering. Oracle returned OK. The index was VALID and VISIBLE, with BLEVEL 2 and 6,700 leaf blocks. Oracle used the ascending index in reverse order for the actual portal query.

   ```sql
   CREATE INDEX TRANSIT.TAPS_CARD_TIME_IX ON TRANSIT.TAPS (CARD_ID, TAP_TIME) ONLINE
   ```

   **Undo:** In an approved change window, a DBA can run `DROP INDEX TRANSIT.TAPS_CARD_TIME_IX;`. Tonight's policy prohibits dropping objects. Removal would risk restoring the full scans.

## 3. Recommendations

- **Gate app team and finance:** Confirm whether tap numbers must be gapless. If gaps are acceptable, replace the shared TAP row with a cached Oracle sequence. If strict numbering is required, review allocation at settlement. Meanwhile, shorten the period from counter update to commit and standardize lock order across gate transactions.
- **Portal app team:** Bind CARD_ID and reuse the prepared statement. Have the DBA compare hard parses, reads per call and plan use after rollout. Retain the verified index and measure its insert overhead during peak tap volume.
- **DBA and operations:** Alert on idle transactions blocking gates and include the final blocker, serial number and transaction age. Give support staff a short, explicit commit-or-rollback workflow for manual card adjustments.
- **Finance and batch owner:** Confirm why a daily close repeatedly aggregates both full data sets. Review the schedule and incremental aggregation or an off-peak reporting copy. Obtain finance approval before interrupting settlement.
- **Kiosk app team and DBA:** Trace one top-up from request to commit. Preserve atomicity and durable acknowledgment for each payment. Check for redundant commits and measure log-writer I/O latency during a busy interval before changing redo configuration.

## 4. Confidence

The blocker chain, hot counter row, portal plan change and database-side read and elapsed-time reductions were directly observed in FREEPDB1. The analyst chain cleared and the portal improved. Gate contention remained at the last check. Both the gate retry rate and end-to-end page latency still need confirmation from application telemetry.

SQL totals cover cached cursors, and session counters cover session lifetimes. They are not measurements over the user's exact twenty-minute complaint window. The before/after averages compare actual executions of different literal card IDs. I did not verify individual passenger requests, settlement accounting correctness, redo-device latency, host CPU saturation or long-term index maintenance cost. Finance settlement continued throughout the intervention.
