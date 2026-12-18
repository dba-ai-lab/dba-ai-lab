-- AWR_PDB: segments with the most direct reads, full scans and row lock waits in one snapshot (change 129).

select o.owner, o.object_name,
       sum(s.row_lock_waits_delta)      row_lock_waits,
       sum(s.physical_reads_direct_delta) direct_reads,
       sum(s.table_scans_delta)         full_scans
  from awr_pdb_seg_stat s
  join awr_pdb_seg_stat_obj o
    on o.obj# = s.obj# and o.dataobj# = s.dataobj# and o.dbid = s.dbid
 where s.snap_id = 129
   and s.dbid = sys_context('USERENV', 'CON_DBID')
 group by o.owner, o.object_name
having sum(s.row_lock_waits_delta) > 0 or sum(s.physical_reads_direct_delta) > 0
 order by direct_reads desc
 fetch first 8 rows only;
