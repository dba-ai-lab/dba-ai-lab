-- Who is blocking whom right now?
set feedback off pagesize 100 linesize 220
prompt === Blocking tree (V$SESSION.BLOCKING_SESSION) ===
with s as (
  select sid, serial#, username, module, action, sql_id, blocking_session,
         decode(state, 'WAITING', event, 'ON CPU') as event, seconds_in_wait, row_wait_obj#
  from   v$session
)
select lpad(' ', 4 * (level - 1)) || s.sid as session_tree,
       s.module, s.action, s.event, s.seconds_in_wait as wait_secs,
       (select o.object_name from dba_objects o where o.object_id = s.row_wait_obj#) as waits_on_object
from   s
where  s.sid in (select blocking_session from s) or s.blocking_session is not null
start  with s.blocking_session is null
connect by prior s.sid = s.blocking_session;

prompt
prompt === Locked objects (V$LOCKED_OBJECT) ===
select l.session_id as sid, s.module, o.owner, o.object_name,
       decode(l.locked_mode, 0, 'None', 1, 'Null', 2, 'Row-S (SS)', 3, 'Row-X (SX)',
              4, 'Share', 5, 'S/Row-X (SSX)', 6, 'Exclusive') as lock_mode,
       s.status
from   v$locked_object l
join   dba_objects o on o.object_id = l.object_id
join   v$session s   on s.sid = l.session_id
order  by o.object_name, l.session_id;
