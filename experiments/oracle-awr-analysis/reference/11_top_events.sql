-- AWR_PDB: top wait events between two snapshots (change 128/129 to your snapshot ids).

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
 fetch first 8 rows only;
