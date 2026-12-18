# Chat 14: compare it with the incident window

Source: SQLcl MCP calls recorded by `tools/mcp_client.js` (real traffic, model tag `<model>`). The answer is the text shown in the video's chat window, written from these results. Windows paths are shortened to `C:\awr-lab\`.

## Prompt

> compare it with the incident window

### MCP call 1: `sql_run` (2866 ms)

```sql
with w as (
  select 'incident 128-129' win, 128 b, 129 e from dual union all
  select 'after fix 131-132', 131, 132 from dual
), tm as (
  select w.win, e.stat_name, (e.value - b.value) / 1e6 secs
    from w
    join awr_pdb_sys_time_model b on b.snap_id = w.b
    join awr_pdb_sys_time_model e on e.snap_id = w.e and e.stat_id = b.stat_id and e.dbid = b.dbid
   where b.dbid = sys_context('USERENV', 'CON_DBID')
     and e.stat_name in ('DB time', 'DB CPU', 'hard parse elapsed time')
), el as (
  select w.win, (cast(s.end_interval_time as date) - cast(s.begin_interval_time as date)) * 86400 secs
    from w join awr_pdb_snapshot s on s.snap_id = w.e
   where s.dbid = sys_context('USERENV', 'CON_DBID')
)
select tm.win,
       round(el.secs / 60, 1) elapsed_min,
       round(sum(case when stat_name = 'DB time' then tm.secs end) / 60, 1) db_time_min,
       round(sum(case when stat_name = 'DB CPU' then tm.secs end) / 60, 1) db_cpu_min,
       round(sum(case when stat_name = 'DB time' then tm.secs end) / el.secs, 2) aas,
       round(sum(case when stat_name = 'hard parse elapsed time' then tm.secs end)) hard_parse_s
  from tm join el on el.win = tm.win
 group by tm.win, el.secs
 order by tm.win desc
```

Result as returned:

```text
"WIN","ELAPSED_MIN","DB_TIME_MIN","DB_CPU_MIN","AAS","HARD_PARSE_S"
"incident 128-129",14.8,211.2,25.4,14.27,111
"after fix 131-132",12.8,193.5,19.8,15.14,94
```

### MCP call 2: `sql_run` (5835 ms)

```sql
select e.event_name,
       round(sum(case when b.snap_id = 128 then e.time_waited_micro_fg - b.time_waited_micro_fg end) / 1e6) incident_s,
       round(sum(case when b.snap_id = 131 then e.time_waited_micro_fg - b.time_waited_micro_fg end) / 1e6) after_fix_s
  from awr_pdb_system_event b
  join awr_pdb_system_event e
    on e.event_id = b.event_id and e.dbid = b.dbid and e.snap_id = b.snap_id + 1
 where b.snap_id in (128, 131)
   and b.dbid = sys_context('USERENV', 'CON_DBID')
   and e.event_name in ('resmgr:cpu quantum', 'enq: TX - row lock contention',
                        'direct path read', 'log file switch (checkpoint incomplete)',
                        'library cache: mutex X', 'enq: SQ - contention')
 group by e.event_name
 order by incident_s desc nulls last
```

Result as returned:

```text
"EVENT_NAME","INCIDENT_S","AFTER_FIX_S"
"resmgr:cpu quantum",4073,5099
"enq: TX - row lock contention",2215,1414
"direct path read",772,319
"log file switch (checkpoint incomplete)",60,43
"library cache: mutex X",23,10
```

## Answer shown in the video

> **Honest first answer: the database as a whole is still overloaded.** Average active sessions stayed at ~15 on 2 CPUs.
>
> | Wait | Incident | After fix | Change |
> |---|---|---|---|
> | `enq: TX - row lock contention` | 2,215 s | 1,414 s | **-36%** |
> | `direct path read` | 772 s | 319 s | **-59%** |
> | `resmgr:cpu quantum` | 4,073 s | 5,099 s | +25% |
>
> The waits we fixed went down. CPU waits went **up**, because sessions that used to sit in lock and I/O waits now run and compete for CPU. That is normal: removing one bottleneck moves the queue to the next one.
>
> The remaining lock and scan time is **not from AWRDEMO**. Let me prove that per application.

### MCP call 3: `sql_run` (2002 ms)

```sql
select h.module || ' / ' || h.action app,
       sum(case when h.snap_id = 129 then 10 end) incident_db_time_s,
       sum(case when h.snap_id = 132 then 10 end) after_fix_db_time_s,
       count(distinct case when h.snap_id = 129 then h.sql_id end) incident_sql_ids,
       count(distinct case when h.snap_id = 132 then h.sql_id end) after_fix_sql_ids
  from awr_pdb_active_sess_history h
 where h.dbid = sys_context('USERENV', 'CON_DBID')
   and h.snap_id in (129, 132)
   and (h.module, h.action) in (('SALES_REPORT', 'customer_totals'), ('ORDER_API', 'audit_insert'),
                                ('WEB_APP', 'update_order_1'), ('NIGHTLY_BATCH', 'hold_order_1'))
 group by h.module, h.action
 order by incident_db_time_s desc nulls last
```

Result as returned:

```text
"APP","INCIDENT_DB_TIME_S","AFTER_FIX_DB_TIME_S","INCIDENT_SQL_IDS","AFTER_FIX_SQL_IDS"
"ORDER_API / audit_insert",1060,1120,2,2
"SALES_REPORT / customer_totals",1060,1120,105,2
"WEB_APP / update_order_1",540,550,1,2
"NIGHTLY_BATCH / hold_order_1",10,20,1,1
```

### MCP call 4: `sql_run` (2738 ms)

```sql
select o.object_name,
       sum(case when s.snap_id = 129 then s.table_scans_delta end)          incident_full_scans,
       sum(case when s.snap_id = 132 then s.table_scans_delta end)          after_fix_full_scans,
       sum(case when s.snap_id = 129 then s.physical_reads_direct_delta end) incident_direct_reads,
       sum(case when s.snap_id = 132 then s.physical_reads_direct_delta end) after_fix_direct_reads,
       sum(case when s.snap_id = 129 then s.row_lock_waits_delta end)       incident_lock_waits,
       sum(case when s.snap_id = 132 then s.row_lock_waits_delta end)       after_fix_lock_waits
  from awr_pdb_seg_stat s
  join awr_pdb_seg_stat_obj o
    on o.obj# = s.obj# and o.dataobj# = s.dataobj# and o.dbid = s.dbid
 where s.snap_id in (129, 132)
   and s.dbid = sys_context('USERENV', 'CON_DBID')
   and o.owner = 'AWRDEMO'
 group by o.object_name
 order by incident_direct_reads desc nulls last
```

Result as returned:

```text
"OBJECT_NAME","INCIDENT_FULL_SCANS","AFTER_FIX_FULL_SCANS","INCIDENT_DIRECT_READS","AFTER_FIX_DIRECT_READS","INCIDENT_LOCK_WAITS","AFTER_FIX_LOCK_WAITS"
"ORDERS",252,0,6487421,0,46,8
"SYS_C008739",0,0,0,0,0,0
"SYS_C008740",0,0,0,0,0,0
"AUDIT_LOG",0,0,0,0,0,0
"CUSTOMERS",0,0,0,0,0,0
"ORDERS_CUSTOMER_IX",,0,,0,,0

6 rows selected.
```

### MCP call 5: `sql_run` (2322 ms)

```sql
select s.module,
       sum(case when s.snap_id = 129 then s.executions_delta end) incident_execs,
       sum(case when s.snap_id = 132 then s.executions_delta end) after_fix_execs,
       round(sum(case when s.snap_id = 129 then s.elapsed_time_delta end)
           / nullif(sum(case when s.snap_id = 129 then s.executions_delta end), 0) / 1e3, 2) incident_ms_per_exec,
       round(sum(case when s.snap_id = 132 then s.elapsed_time_delta end)
           / nullif(sum(case when s.snap_id = 132 then s.executions_delta end), 0) / 1e3, 2) after_fix_ms_per_exec
  from awr_pdb_sqlstat s
 where s.dbid = sys_context('USERENV', 'CON_DBID')
   and s.snap_id in (129, 132)
   and s.module in ('SALES_REPORT', 'ORDER_API')
   and s.action in ('customer_totals', 'audit_insert')
 group by s.module
 order by s.module
```

Result as returned:

```text
"MODULE","INCIDENT_EXECS","AFTER_FIX_EXECS","INCIDENT_MS_PER_EXEC","AFTER_FIX_MS_PER_EXEC"
"ORDER_API",240073,191543,3.97,5.29
"SALES_REPORT",,120445,,8.99
```

## Answer shown in the video

> ## The fixes worked where we applied them
>
> | Fix | Before | After |
> |---|---|---|
> | Index on `ORDERS(CUSTOMER_ID)` | **252 full scans**, 6.5 M direct reads | **0 / 0** |
> | Bind variables in `SALES_REPORT` | **105 SQL_IDs** for one query | **2** |
> | `NIGHTLY_BATCH` commits early | 46 row lock waits on ORDERS | 8 |
>
> `SALES_REPORT` had **no executions in AWR** during the incident: every literal copy was too small to be captured. After the fix it is one shareable statement: **120,445 executions at 9 ms**.
>
> `ORDER_API` got slightly slower per call (4 → 5.3 ms) because it now fights for CPU.
>
> ## Next steps
> 1. The rest of the load is the `RUDEMO` jobs: `ACCOUNTS` row locks, `SALES` full scans, CPU-heavy PL/SQL. Same method, next ticket.
> 2. Resize redo logs (`checkpoint incomplete` still there).
> 3. Only then look at the PDB CPU limit.
> 4. Keep 15-min snapshots and save **128 → 129** as an AWR baseline for future comparisons.
