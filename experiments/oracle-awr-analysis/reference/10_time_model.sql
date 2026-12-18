-- AWR_PDB: DB time, DB CPU and average active sessions between two snapshots (change 128/129 to your snapshot ids).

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
 group by el.secs;
