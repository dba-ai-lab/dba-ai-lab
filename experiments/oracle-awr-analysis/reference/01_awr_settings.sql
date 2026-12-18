-- Is AWR usable here? Diagnostics Pack parameter, snapshot interval and retention, how many snapshots exist (run as SYSTEM in FREEPDB1).

select name, value
  from v$parameter
 where name in ('control_management_pack_access', 'statistics_level', 'awr_pdb_autoflush_enabled')
 order by name;

select c.snap_interval, c.retention,
       count(s.snap_id) snapshots,
       to_char(max(s.end_interval_time), 'YYYY-MM-DD HH24:MI') last_snapshot
  from awr_pdb_wr_control c
  left join awr_pdb_snapshot s on s.dbid = c.dbid
 group by c.snap_interval, c.retention;
