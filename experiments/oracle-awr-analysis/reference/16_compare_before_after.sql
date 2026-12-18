-- Before vs after: load, top events, per-app SQL IDs, segment scans, executions and ms per execution (my snapshot ids: incident 128-129, after fix 131-132).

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
 order by tm.win desc;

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
 order by incident_s desc nulls last;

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
 order by incident_db_time_s desc nulls last;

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
 order by incident_direct_reads desc nulls last;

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
 order by s.module;
