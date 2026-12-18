-- Literal SQL hiding from the top list: many SQL_IDs with one FORCE_MATCHING_SIGNATURE (ASH samples are 10 s each in AWR; change 129).

select h.module,
       h.force_matching_signature,
       count(distinct h.sql_id)   distinct_sql_ids,
       count(*) * 10              db_time_s,
       min(h.sql_id)              sample_sql_id
  from awr_pdb_active_sess_history h
 where h.snap_id = 129
   and h.dbid = sys_context('USERENV', 'CON_DBID')
   and h.force_matching_signature <> 0
 group by h.module, h.force_matching_signature
having count(distinct h.sql_id) > 5
 order by distinct_sql_ids desc;
