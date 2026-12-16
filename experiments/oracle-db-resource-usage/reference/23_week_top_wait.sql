-- This week's top SQL by wait time (AWR)
set feedback off pagesize 100 linesize 220
prompt === Top SQL by wait time (elapsed minus CPU), last 7 days (DBA_HIST_SQLSTAT) ===
select st.sql_id,
       max(st.module) as module,
       round(sum(st.elapsed_time_delta - st.cpu_time_delta) / 1e6) as wait_sec,
       round(sum(st.apwait_delta) / 1e6) as app_lock_sec,
       round(sum(st.iowait_delta) / 1e6) as user_io_sec,
       round(sum(st.ccwait_delta) / 1e6) as concurrency_sec,
       (select substr(regexp_replace(dbms_lob.substr(t.sql_text, 200, 1), '\s+', ' '), 1, 44)
        from dba_hist_sqltext t where t.sql_id = st.sql_id and rownum = 1) as sql_text
from   dba_hist_sqlstat st
join   dba_hist_snapshot sn on sn.snap_id = st.snap_id and sn.dbid = st.dbid and sn.instance_number = st.instance_number
where  sn.begin_interval_time > sysdate - 7
and    not exists (select 1 from dba_hist_sqltext c where c.sql_id = st.sql_id and c.command_type = 47)
group  by st.sql_id
order  by sum(st.elapsed_time_delta - st.cpu_time_delta) desc
fetch first 10 rows only;

prompt
prompt === Top wait events, last 7 days (DBA_HIST_ACTIVE_SESS_HISTORY, 1 sample = ~10 s) ===
select nvl(event, 'ON CPU') as event, nvl(wait_class, 'CPU') as wait_class,
       count(*) * 10 as approx_db_time_sec,
       round(100 * ratio_to_report(count(*)) over (), 1) as pct
from   dba_hist_active_sess_history
where  sample_time > sysdate - 7
and    session_type = 'FOREGROUND'
group  by event, wait_class
order  by count(*) desc
fetch first 8 rows only;
