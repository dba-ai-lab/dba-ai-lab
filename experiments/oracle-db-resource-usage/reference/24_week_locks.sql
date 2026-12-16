-- This week: who blocked whom? (AWR: DBA_HIST_ACTIVE_SESS_HISTORY)
set feedback off pagesize 100 linesize 220
prompt === Row lock waits by waiter and blocker, last 7 days ===
with ash as (
  select sample_id, dbid, instance_number, session_id, session_serial#, module, sql_id, event,
         session_state, blocking_session, blocking_session_serial#, current_obj#, sample_time
  from   dba_hist_active_sess_history
  where  sample_time > sysdate - 7
)
select g.waiter_module, g.waiter_sql_id, g.blocker_module, g.blocker_doing, g.approx_wait_sec,
       o.object_name as locked_object
from  (select w.module as waiter_module,
              w.sql_id as waiter_sql_id,
              nvl(b.module, '(not sampled)') as blocker_module,
              nvl(b.event, nvl2(b.module, 'ON CPU', null)) as blocker_doing,
              count(*) * 10 as approx_wait_sec,
              max(w.current_obj#) as obj_id
       from   ash w
       left   join ash b
         on   b.sample_id = w.sample_id and b.instance_number = w.instance_number
        and   b.session_id = w.blocking_session and b.session_serial# = w.blocking_session_serial#
       where  w.event like 'enq: TX%'
       group  by w.module, w.sql_id, b.module, b.event) g
left   join dba_objects o on o.object_id = g.obj_id
order  by g.approx_wait_sec desc
fetch first 8 rows only;

prompt
prompt === Lock waits per day (enqueue events) ===
select to_char(trunc(sample_time), 'YYYY-MM-DD') as day, event, count(*) * 10 as approx_wait_sec
from   dba_hist_active_sess_history
where  sample_time > sysdate - 7
and    event like 'enq:%'
group  by trunc(sample_time), event
order  by 1, 3 desc;
