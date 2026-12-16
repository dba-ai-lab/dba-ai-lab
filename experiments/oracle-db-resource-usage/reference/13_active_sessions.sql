-- What is running right now?
set feedback off pagesize 100 linesize 220
prompt === Active user sessions (V$SESSION) ===
select s.sid, s.username, s.module, s.action, s.sql_id,
       decode(s.state, 'WAITING', s.event, 'ON CPU') as event,
       decode(s.state, 'WAITING', s.wait_class, 'CPU') as wait_class,
       s.last_call_et as secs_active,
       s.blocking_session as blocker
from   v$session s
where  s.type = 'USER'
and    s.status = 'ACTIVE'
and    s.sid <> sys_context('userenv', 'sid')
order  by s.last_call_et desc;

prompt
prompt === All sessions by type and status ===
select type, status, count(*) as sessions
from   v$session
group  by type, status
order  by type desc, status;
