# Three Laps

The SQL behind the "One query. Three laps." Short: the same query driven three times over the same table,
with a pit stop in between. Lap 1 is a full table scan, lap 2 an index range scan, lap 3 reads one partition.
The film's lap times are made up. This script gives you the real ones from your own database.

Short: [One Query, Three Laps](https://youtube.com/shorts/ngQcS_Vjh1w) · Write-up: [One Query, Three Laps: I Ran My 3D Tuning Film in a Real Oracle Lab](https://www.dba-ai-lab.com/2026/12/one-query-three-laps-i-ran-my-3d-tuning.html) · More 3D films: [3D Database Worlds](https://www.dba-ai-lab.com/2026/12/3d-database-worlds-7-short-films-of.html)

## What it does

1. Creates `LAP_TELEMETRY`: 4,800,000 laps over the 365 days of 2026, about 13,150 a day.
   Each day is scattered over the whole table on purpose (`mod(n * 7919, 365)`).
2. Lap 1: `WHERE race_date = DATE '2026-11-29'` with no index. Prints the plan with
   `DBMS_XPLAN.DISPLAY_CURSOR(format => 'ALLSTATS LAST')`.
3. Pit stop 1: `DBMS_STATS.GATHER_TABLE_STATS` and `CREATE INDEX telem_date_ix ON lap_telemetry (race_date)`.
4. Lap 2, then the clustering factor of the index.
5. Pit stop 2: `ALTER TABLE ... MODIFY PARTITION BY RANGE (race_date) INTERVAL (NUMTODSINTERVAL(1,'DAY')) ... ONLINE`.
6. Lap 3, with `+PARTITION` so you see Pstart and Pstop.
7. Drops the table.

It writes only its own table (about 500 MB) and drops it at the end. Run it in a scratch schema, not in production.

## How to run it

```sql
-- sqlplus or SQLcl, connected to a scratch user with CREATE TABLE and ~500 MB quota
@three-laps.sql
```

`DISPLAY_CURSOR` needs SELECT on `V$SESSION`, `V$SQL`, `V$SQL_PLAN` and `V$SQL_PLAN_STATISTICS_ALL`
(or the `SELECT_CATALOG_ROLE`). Online conversion to a partitioned table needs Oracle 12.2 or later.

## What I got (Oracle AI Database 26ai Free 23.26.3, Docker, 16 GB laptop)

| Lap | Plan | Elapsed | Buffers |
|---|---|---|---|
| 1 | TABLE ACCESS FULL | 0.33 s | 60,609 |
| 2 | INDEX RANGE SCAN + TABLE ACCESS BY INDEX ROWID BATCHED | 0.36 s | 13,189 |
| 3 | PARTITION RANGE SINGLE + TABLE ACCESS FULL | 0.01 s | 170 |

```
Lap 2
| Id  | Operation                            | Name          | A-Rows | Buffers |
|   0 | SELECT STATEMENT                     |               |     20 |   13189 |
|   1 |  HASH GROUP BY                       |               |     20 |   13189 |
|   2 |   TABLE ACCESS BY INDEX ROWID BATCHED| LAP_TELEMETRY |  13151 |   13189 |
|*  3 |    INDEX RANGE SCAN                  | TELEM_DATE_IX |  13151 |      38 |

INDEX_NAME     CLUSTERING_FACTOR LEAF_BLOCKS
TELEM_DATE_IX            4800000       12733

Lap 3
| Id  | Operation               | Name          | Pstart| Pstop | A-Rows | Buffers |
|   0 | SELECT STATEMENT        |               |       |       |     20 |     170 |
|   1 |  HASH GROUP BY          |               |       |       |     20 |     170 |
|   2 |   PARTITION RANGE SINGLE|               |   334 |   334 |  13151 |     170 |
|*  3 |    TABLE ACCESS FULL    | LAP_TELEMETRY |   334 |   334 |  13151 |     170 |
```

Lap 2 read a fifth of the blocks and was still a little slower than the full scan. The clustering factor equals
the number of rows, so each of the 13,151 rows was its own single-block read, while the full scan reads in big
multiblock chunks. Load the table in date order and lap 2 should look very different. Lap 3 only touches
partition 334 (2026-11-29) and needs 170 buffers.

Your timings will differ. The buffers should be close.
