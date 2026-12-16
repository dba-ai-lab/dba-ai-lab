-- This week's top SQL by physical I/O (AWR: DBA_HIST_SQLSTAT)
set feedback off pagesize 100 linesize 220
prompt === Top SQL by physical reads, last 7 days (DBA_HIST_SQLSTAT) ===
select st.sql_id,
       max(st.module) as module,
       sum(st.executions_delta) as executions,
       round(sum(st.physical_read_bytes_delta) / 1024 / 1024 / 1024, 1) as read_gb,
       round(sum(st.physical_write_bytes_delta) / 1024 / 1024 / 1024, 1) as write_gb,
       round(sum(st.iowait_delta) / 1e6) as io_wait_sec,
       (select substr(regexp_replace(dbms_lob.substr(t.sql_text, 200, 1), '\s+', ' '), 1, 48)
        from dba_hist_sqltext t where t.sql_id = st.sql_id and rownum = 1) as sql_text
from   dba_hist_sqlstat st
join   dba_hist_snapshot sn on sn.snap_id = st.snap_id and sn.dbid = st.dbid and sn.instance_number = st.instance_number
where  sn.begin_interval_time > sysdate - 7
and    not exists (select 1 from dba_hist_sqltext c where c.sql_id = st.sql_id and c.command_type = 47)
group  by st.sql_id
order  by sum(st.physical_read_bytes_delta) + sum(st.physical_write_bytes_delta) desc
fetch first 10 rows only;
