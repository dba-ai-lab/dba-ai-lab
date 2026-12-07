# TRANSIT incident report — FREEPDB1

The card-history query improved from 758 ms to 19 ms per execution in Oracle. The analyst transaction that blocked gates was cleared. Gate service remains degraded because concurrent taps still queue on one counter row.

## 1. Findings

1. **Gates serialize on the TAP counter.** Seven of eight GATE_API sessions initially waited on SID 19. Later, six still waited on `enq: TX - row lock contention` for SQL_ID `5qkwc4nx26d4t`. The wait coordinates matched TRANSIT.FARE_COUNTER, object 82403, block 249742, slot 0, the TAP row. TOPUP occupies slot 1. The UPDATE increments the counter and returns its value. It accumulated 2,863.3 s elapsed, 16.8 s CPU and just 3 disk reads over 9,834 executions. Gate sessions accumulated 2,691.7 s of TX row-lock waits, including card waits. The counter holder changed between samples. Terminating individual gate sessions would interrupt fares while leaving the queue in place.
2. **An idle analyst transaction amplified the gate queue.** OPS_ANALYST SID 177, serial 16324, was waiting for its client with an open transaction dating from 23:10:30 database time, 40 undo records and a mode-3 lock on CARDS. Its previous SQL_ID `bh1cd048d1ht7` updated the note on cards 1 through 40. Gate SID 62 waited directly on 177 on CARDS (object 82397), while six other gates waited on 62 on FARE_COUNTER. The card-lock SQL `0tzgycatrfndc` specifies `FOR UPDATE WAIT 3`, consistent with the reported retries. SID 177 disappeared after intervention. Subsequent samples still showed gates waiting for other gates on TAP.
3. **Card history was the largest observed SQL family by CPU and reads.** Portal SIDs 66 and 225 ran SQL_IDs `fgu326hvznx1y` and `8rd57g7fn5sr1`, requesting the latest ten taps for different literal card IDs. Plan 936554091 scanned TAPS (2 million rows in current statistics) and sorted for the top ten. The existing time index starts with STATION_ID. Across force-matching signature `17654979188115856624`, 943 cached statements accounted for 946 executions, 346 CPU seconds and 21,668,235 disk reads in the initial aggregate. After indexing, SQL_IDs `1vua1jxyzf40p` and `gs8x5pv36ncqb` used a descending index range scan and stopkey, plan 3280621761. Cached plan averages were 23,009.4 versus 12.9 buffer gets and 758.4 versus 19.1 ms per execution (1,203 old-plan and 749 new-plan executions). Literal SQL remains costly. Portal sessions recorded 2,193 hard parses out of 2,269 parses.
4. **Commit acknowledgement added latency.** KIOSK_API recorded 10,738 `log file sync` waits totaling 151.5 s (14.1 ms average). GATE_API recorded 8,138 totaling 87.5 s (10.8 ms average). One sample caught gate SID 220 in `log file sync` with four gates naming it as their blocker. Kiosk sessions also accumulated 99.4 s over 33 TX row-lock waits. These counters establish where clients waited. They do not identify a redo storage fault.
5. **Settlement competed for read bandwidth.** Finance SID 226, serial 14907, ran repeated whole-dataset aggregates. At one sample the zone/fare query `53fy2bz9tf584` and channel/top-up query `55d1smht08fdf` had each executed 47 times, accounting for 1,080,110 and 789,843 disk reads respectively. The session accumulated 29.1 s in direct path reads. No sampled gate lock chain implicated settlement. It continued running.

## 2. Actions taken

1. Released the demonstrated root blocker. The exact statement returned OK.

```sql
alter system kill session '177,16324' immediate
```

Oracle rolls back the session's uncommitted transaction. A session kill has no undo. The analyst can reconnect. Operations should verify the intended note corrections before authorizing any re-entry.

2. Added an online index whose leading column locates one card and whose second column supports a newest-first scan. The exact statement returned OK.

```sql
create index TRANSIT.TAPS_CARD_TIME_IX on TRANSIT.TAPS (CARD_ID, TAP_TIME) online
```

Verified VALID and VISIBLE status and actual use by portal cursors. The rollback statement is `DROP INDEX TRANSIT.TAPS_CARD_TIME_IX`. Dropping objects requires a separately approved change under tonight's policy. These were the only two database changes.

## 3. Recommendations

- **Gate app team and DBA, urgent.** Confirm whether TAP IDs must be gapless. If gaps are acceptable, replace the shared counter update with a cached Oracle sequence. If gaplessness is required, agree on a design with finance that moves numbering outside the gate response path. Shorten the transaction holding the counter and test concurrent taps, card-lock timeouts and retry idempotency.
- **Operations and DBA.** Review the rolled-back analyst work. Use short, explicitly completed transactions for manual corrections and alert on idle transactions blocking production sessions.
- **Portal app team.** Bind the card ID and reuse the prepared statement. Track hard parses, buffer gets and page p95 after deployment. **DBA** should monitor index maintenance cost on tap inserts.
- **DBA and kiosk/gate teams.** Correlate commit rates with LGWR write latency and redo-device latency during peak load. Check transaction boundaries while preserving fare and top-up durability.
- **Finance and batch team.** Confirm the required close frequency and cutoff. Evaluate incremental or off-peak aggregation and reconcile totals before changing the job. Finance approval is required before stopping it.

## 4. Confidence

High confidence in the captured lock chain, the recurring TAP-row queue and the portal plan improvement. Session snapshots establish individual blockers at sample time. SQL and wait counters cover different observation windows and may overlap. The plan timings are database averages, not passenger-page percentiles.

The number of rejected taps, the cause of each retry and recovery at the passenger interface remain unverified. No application logs, gate telemetry, storage-device measurements or finance reconciliation were checked. The remaining counter contention is visible in Oracle. Its customer impact should be measured at the gates.
