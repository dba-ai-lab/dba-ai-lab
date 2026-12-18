-- Map clock times to AWR snapshots: which snapshot interval covers 00:15 to 00:27 (change the timestamps).

select snap_id,
       to_char(begin_interval_time, 'YYYY-MM-DD HH24:MI:SS') begin_time,
       to_char(end_interval_time,   'YYYY-MM-DD HH24:MI:SS') end_time
  from awr_pdb_snapshot
 where dbid = sys_context('USERENV', 'CON_DBID')
   and end_interval_time   >= timestamp '2026-11-25 00:15:00'
   and begin_interval_time <= timestamp '2026-11-25 00:27:00'
 order by snap_id;
