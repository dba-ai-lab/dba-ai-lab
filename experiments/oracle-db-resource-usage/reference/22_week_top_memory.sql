-- This week's top SQL by memory (AWR: ASH history for PGA/TEMP, SQLSTAT for buffer cache)
set feedback off pagesize 100 linesize 220
prompt === Top SQL by PGA and TEMP, last 7 days (DBA_HIST_ACTIVE_SESS_HISTORY) ===
select nvl(h.sql_id, h.top_level_sql_id) as sql_id,
       max(h.module) as module,
       round(max(h.pga_allocated) / 1024 / 1024) as max_pga_mb,
       round(avg(h.pga_allocated) / 1024 / 1024) as avg_pga_mb,
       round(max(nvl(h.temp_space_allocated, 0)) / 1024 / 1024) as max_temp_mb,
       count(*) as ash_samples
from   dba_hist_active_sess_history h
where  h.sample_time > sysdate - 7
and    h.session_type = 'FOREGROUND'
group  by nvl(h.sql_id, h.top_level_sql_id)
order  by max(h.pga_allocated) desc nulls last
fetch first 8 rows only;

prompt
prompt === Top SQL by buffer cache use (logical reads) and shared pool memory, last 7 days (DBA_HIST_SQLSTAT) ===
select st.sql_id,
       max(st.module) as module,
       round(sum(st.buffer_gets_delta) / 1e6, 1) as buffer_gets_m,
       round(max(st.sharable_mem) / 1024) as sharable_kb,
       sum(st.executions_delta) as executions,
       (select substr(regexp_replace(dbms_lob.substr(t.sql_text, 200, 1), '\s+', ' '), 1, 44)
        from dba_hist_sqltext t where t.sql_id = st.sql_id and rownum = 1) as sql_text
from   dba_hist_sqlstat st
join   dba_hist_snapshot sn on sn.snap_id = st.snap_id and sn.dbid = st.dbid and sn.instance_number = st.instance_number
where  sn.begin_interval_time > sysdate - 7
and    not exists (select 1 from dba_hist_sqltext c where c.sql_id = st.sql_id and c.command_type = 47)
group  by st.sql_id
order  by sum(st.buffer_gets_delta) desc
fetch first 8 rows only;
