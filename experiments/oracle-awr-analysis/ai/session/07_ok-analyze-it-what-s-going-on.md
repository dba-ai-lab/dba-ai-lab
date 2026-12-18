# Chat 07: ok analyze it, what's going on?

Source: SQLcl MCP calls recorded by `tools/mcp_client.js` (real traffic, model tag `<model>`). The answer is the text shown in the video's chat window, written from these results. Windows paths are shortened to `C:\awr-lab\`.

## Prompt

> ok analyze it, what's going on?

### MCP call 1: `sql_run` (3081 ms)

```sql
with tm as (
  select e.stat_name,
         (e.value - b.value) / 1e6 secs
    from awr_pdb_sys_time_model b
    join awr_pdb_sys_time_model e
      on e.stat_id = b.stat_id and e.dbid = b.dbid
   where b.snap_id = 128 and e.snap_id = 129
     and b.dbid = sys_context('USERENV', 'CON_DBID')
), el as (
  select (cast(end_interval_time as date) - cast(begin_interval_time as date)) * 86400 secs
    from awr_pdb_snapshot
   where snap_id = 129 and dbid = sys_context('USERENV', 'CON_DBID')
)
select round(el.secs / 60, 1)                                   elapsed_min,
       round(max(case when stat_name = 'DB time' then tm.secs end) / 60, 1) db_time_min,
       round(max(case when stat_name = 'DB CPU'  then tm.secs end) / 60, 1) db_cpu_min,
       round(max(case when stat_name = 'DB time' then tm.secs end) / el.secs, 2) avg_active_sessions
  from tm cross join el
 group by el.secs
```

Result as returned:

```text
"ELAPSED_MIN","DB_TIME_MIN","DB_CPU_MIN","AVG_ACTIVE_SESSIONS"
14.8,211.2,25.4,14.27
```

### MCP call 2: `sql_run` (1953 ms)

```sql
select e.event_name, e.wait_class,
       e.total_waits_fg - b.total_waits_fg                         waits,
       round((e.time_waited_micro_fg - b.time_waited_micro_fg) / 1e6) time_s,
       round((e.time_waited_micro_fg - b.time_waited_micro_fg) / 1e3
             / nullif(e.total_waits_fg - b.total_waits_fg, 0), 1)  avg_ms
  from awr_pdb_system_event b
  join awr_pdb_system_event e
    on e.event_id = b.event_id and e.dbid = b.dbid
 where b.snap_id = 128 and e.snap_id = 129
   and b.dbid = sys_context('USERENV', 'CON_DBID')
   and e.wait_class <> 'Idle'
 order by time_s desc
 fetch first 8 rows only
```

Result as returned:

```text
"EVENT_NAME","WAIT_CLASS","WAITS","TIME_S","AVG_MS"
"resmgr:cpu quantum","Scheduler",36245,4073,112.4
"enq: TX - row lock contention","Application",511,2215,4335.1
"direct path read","User I/O",113274,772,6.8
"log file switch (checkpoint incomplete)","Configuration",54,60,1116.5
"enq: KO - fast object checkpoint","Application",60,47,777.1
"db file sequential read","User I/O",4035,30,7.4
"buffer busy waits","Concurrency",605,26,42.3
"library cache: mutex X","Concurrency",825,23,27.4

8 rows selected.
```

### MCP call 3: `sql_run` (1094 ms)

```sql
select e.stat_name,
       round((e.value - b.value) / 1e6) secs
  from awr_pdb_sys_time_model b
  join awr_pdb_sys_time_model e
    on e.stat_id = b.stat_id and e.dbid = b.dbid
 where b.snap_id = 128 and e.snap_id = 129
   and b.dbid = sys_context('USERENV', 'CON_DBID')
   and e.stat_name in ('DB time', 'DB CPU', 'sql execute elapsed time',
                       'sequence load elapsed time', 'parse time elapsed',
                       'hard parse elapsed time', 'PL/SQL execution elapsed time')
 order by secs desc
```

Result as returned:

```text
"STAT_NAME","SECS"
"DB time",12673
"sql execute elapsed time",12618
"DB CPU",1522
"PL/SQL execution elapsed time",1481
"parse time elapsed",303
"hard parse elapsed time",111

6 rows selected.
```

## Answer shown in the video

> ## Summary of 128 → 129
>
> **211 minutes of DB time in 14.8 minutes = 14.3 average active sessions on a 2-CPU instance.** The database was overloaded about 7x.
>
> Only **25 min (12%)** of DB time was CPU. The other 88% was waiting:
>
> | # | Event | Time | Avg wait | What it means |
> |---|---|---|---|---|
> | 1 | `resmgr:cpu quantum` | 4,073 s | 112 ms | Sessions queue for CPU, Resource Manager throttles them |
> | 2 | `enq: TX - row lock contention` | 2,215 s | **4.3 s** | Few waits, very long: someone holds row locks |
> | 3 | `direct path read` | 772 s | 6.8 ms | Large full table scans |
> | 4 | `log file switch (checkpoint incomplete)` | 60 s | 1.1 s | Redo logs too small for this load |
>
> Hard parse is only 111 s, but keep it in mind: literal SQL does not always show up in the top list.
>
> **Next:** find which SQL and which sessions sit behind each wait.
