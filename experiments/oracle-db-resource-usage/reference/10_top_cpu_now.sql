-- Which sessions burn the most CPU right now?
-- Method: read DB CPU per session, wait 5 seconds, read again. No objects are created.
set feedback off pagesize 100 linesize 220
var snap clob
begin
  select json_arrayagg(json_object('sid' value sid, 'v' value value) returning clob)
  into   :snap
  from   v$sess_time_model where stat_name = 'DB CPU';
  dbms_session.sleep(5);
end;
/
prompt === Top CPU sessions in the last 5 seconds (V$SESS_TIME_MODEL delta) ===
select s.sid, s.username, s.module, s.action, s.sql_id,
       round((t.value - j.v) / 1e6 / 5 * 100) as cpu_pct_of_1_core,
       decode(s.state, 'WAITING', s.event, 'ON CPU') as now_doing
from   v$sess_time_model t
join   json_table(:snap, '$[*]' columns (sid number path '$.sid', v number path '$.v')) j on j.sid = t.sid
join   v$session s on s.sid = t.sid
where  t.stat_name = 'DB CPU'
and    s.type = 'USER'
order  by t.value - j.v desc
fetch first 8 rows only;

prompt
prompt === Last 5 minutes: ON CPU samples per session (V$ACTIVE_SESSION_HISTORY) ===
select session_id as sid, module, action, sql_id, count(*) as cpu_samples,
       round(100 * ratio_to_report(count(*)) over (), 1) as pct_of_db_cpu
from   v$active_session_history
where  sample_time > sysdate - interval '5' minute
and    session_state = 'ON CPU'
and    session_type = 'FOREGROUND'
group  by session_id, module, action, sql_id
order  by cpu_samples desc
fetch first 8 rows only;
