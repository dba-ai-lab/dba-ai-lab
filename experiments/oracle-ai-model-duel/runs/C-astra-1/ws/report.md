# TRANSIT on-call incident report

FREEPDB1, 5 December 2026. **Partially mitigated.** The dashboard is using the new index, and the support transaction blocking card access has cleared. Gate requests still queue on the shared fare counter. Gate timeout rates and dashboard response times need confirmation from the application team.

## 1. Findings

1. **The gate counter was the largest source of database wait time and remains unresolved.** Six GATE_API sessions (62, 64, 175, 177, 225, 226) initially waited behind SID 63 on `enq: TX - row lock contention`, running SQL_ID `5qkwc4nx26d4t`. It increments `FARE_COUNTER.LAST_VALUE` and returns the new value. Oracle captured the counter-name bind as `TAP`. A second sample showed six gates behind SID 225 on the same row (file 24, block 249742, row 0). At 22:48 six gates waited behind SID 175. The counter update accumulated 2,470 elapsed seconds against 8 CPU seconds over 4,747 executions. Killing a gate worker would roll back a fare transaction while leaving every gate dependent on the next holder.
2. **Dashboard refreshes repeatedly scanned the two-million-row TAPS table.** Dashboard SIDs 68, 228 and 229 showed `direct path read`. SQL_ID `59x92gjy1xvry` aggregated count and fare for station 13 over the last hour. Plan 3930871230 used `TABLE ACCESS FULL`. The existing TAPS indexes led with TAP_ID or CARD_ID. At 22:46:24 the query family had consumed 25,125,881 buffer gets and 1,166.475 elapsed seconds over 1,095 executions, about 22,946 gets and 1.07 seconds per execution. Station IDs were embedded as literals. An earlier sample had 276 SQL texts, 722 parse calls and 753 executions for force-matching signature `9683194407784722733`. After the index build, plan 2286862258 used an index range scan. For example, SQL_ID `05k1fhnrxmzjt` recorded 46 gets and 22.9 ms total over 14 executions. This is a database-side example, not a page-latency percentile.
3. **An uncommitted support update separately blocked card access.** Inactive SUPPORT_DESK SID 210, serial 50720, had an open transaction dating from 22:38:38, using two undo blocks. Its previous SQL_ID `d7p891cu13ybf` updated the note on cards with IDs between 201 and 240. KIOSK_API SID 227 was waiting directly on 210 in `enq: TX - row lock contention` while executing `0tzgycatrfndc`, a card lookup with `FOR UPDATE WAIT 3`. Both gate and kiosk sessions used that lookup. A kiosk was directly observed waiting on support. After intervention, all three kiosks were sampled without blockers. SID 210 later belonged to a different session, serial 58669.
4. **The finance rollup added recurring scan load.** TRANSIT_BATCH SID 65, serial 30427, module REVENUE_ROLLUP, executed a zone aggregate with a full TAPS scan (`53fy2bz9tf584`) and a channel aggregate with a full TOP_UPS scan (`55d1smht08fdf`). Each had run 56 times, consuming 71 and 51 CPU seconds respectively and 147 and 109 elapsed seconds. SID 65 was observed in `direct path read`. No sampled gate or kiosk lock chain pointed to it. It continued running.

Between 22:44:09 and 22:48:27, database-wide TX row-lock wait time grew by 1,571.70 seconds, versus 178.33 seconds for `log file sync` and 103.28 seconds for `direct path read`. Wait time adds across concurrent sessions. These totals include other work and the online build.

## 2. Actions taken

**Terminated the identified support blocker** so card requests could acquire locks. Exact SQL executed:

```sql
alter system kill session '210,50720' immediate
```

Oracle rolls back the session's uncommitted work. Termination has no SQL undo. Support can reconnect, review the intended card IDs and reapply the business change in a new transaction if still appropriate.

**Built a covering index online** for the station equality predicate, the time range and the fare aggregate. Exact SQL executed:

```sql
CREATE INDEX transit.taps_station_time_fare_ix ON transit.taps (station_id, tap_time, fare) ONLINE
```

Verified VALID and VISIBLE, with 2,004,607 index entries, and confirmed use by executed dashboard cursors. To reverse under a separately approved change, run `DROP INDEX transit.taps_station_time_fare_ix`. Tonight's policy prohibits drops. These were the only two database changes.

## 3. Recommendations

- **Gate app team and DBA, highest priority.** Confirm whether TAP IDs must be gapless with the fare-accounting owner. If gaps are acceptable, replace the shared increment with a cached Oracle sequence. If strict numbering is required, review allocation and reconciliation with finance. Trace the time from counter acquisition to commit, shorten the critical section while preserving fare atomicity, and load-test with concurrent gates. Track gate timeout rate and p95/p99 latency.
- **Dashboard team and DBA.** Bind the station ID and reuse the prepared statement. Measure refresh latency across busy and quiet stations, check plan adoption, and monitor index maintenance cost on tap inserts. The observed cursor-sharing setting was EXACT. Application binds address the literal churn without a PDB-wide setting change.
- **Support lead and DBA.** Review the rolled-back note change with the operator. Make commit or rollback explicit before leaving a support session, and alert on idle transactions that block production card requests.
- **Finance and batch owner.** Verify why both whole-table aggregates repeat during a weekly run. Assess incremental aggregation or an off-peak schedule. Finance approval is required before stopping the rollup.
- **DBA.** Trend commit latency alongside gate throughput after the counter fix. The interval included 8,132 additional log-file-sync waits averaging about 22 ms. Check redo write latency and commit frequency before selecting a remedy.

## 4. Confidence

High confidence in the gate serialization, the support-to-kiosk lock chain, and the dashboard access-path change. The gate blocker rotated across repeated samples, the counter bind was captured, and executed dashboard cursors showed the new plan. The finance scans and their CPU cost were directly observed. Their share of user-facing latency is uncertain.

The check used live Oracle session snapshots and cumulative cursor and wait counters. Cursor invalidation and reload can change those counters. The indexed example demonstrates the new access cost for one literal. Application logs, individual rejection codes, browser timing, host storage telemetry and a historical pre-incident baseline were outside this check. The exact onset and the number of failed requests remain unverified.
