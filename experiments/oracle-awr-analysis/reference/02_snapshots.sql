-- The latest AWR snapshots with their length in minutes: check the window you are about to report on.

select snap_id,
       to_char(begin_interval_time, 'YYYY-MM-DD HH24:MI:SS') begin_time,
       to_char(end_interval_time,   'YYYY-MM-DD HH24:MI:SS') end_time,
       round((cast(end_interval_time as date) - cast(begin_interval_time as date)) * 1440, 1) minutes
  from awr_pdb_snapshot
 order by snap_id desc
 fetch first 2 rows only;
