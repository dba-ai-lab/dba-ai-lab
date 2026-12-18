-- AWR_PDB: top 10 SQL by elapsed time in one snapshot, with CPU, application wait and I/O wait (change 129 to your end snapshot).

select s.sql_id, s.module,
       sum(s.executions_delta)                       execs,
       round(sum(s.elapsed_time_delta) / 1e6)       elapsed_s,
       round(sum(s.cpu_time_delta) / 1e6)           cpu_s,
       round(sum(s.ccwait_delta + s.clwait_delta + s.apwait_delta) / 1e6) app_wait_s,
       round(sum(s.iowait_delta) / 1e6)             io_wait_s,
       substr(dbms_lob.substr(t.sql_text, 60, 1), 1, 60) sql_text
  from awr_pdb_sqlstat s
  left join awr_pdb_sqltext t on t.sql_id = s.sql_id and t.dbid = s.dbid
 where s.snap_id = 129
   and s.dbid = sys_context('USERENV', 'CON_DBID')
   and s.module not like 'claude%'
 group by s.sql_id, s.module, dbms_lob.substr(t.sql_text, 60, 1)
 order by elapsed_s desc
 fetch first 10 rows only;
