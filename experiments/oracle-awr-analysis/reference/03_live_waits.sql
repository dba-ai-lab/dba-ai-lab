-- Live: what every active user session is doing or waiting on right now, and who blocks it.

select s.sid, s.module, s.action, s.sql_id,
       case when s.state = 'WAITING' then s.event else 'ON CPU' end activity,
       s.wait_class, s.seconds_in_wait secs, s.blocking_session blocker
  from v$session s
 where s.status = 'ACTIVE'
   and s.type = 'USER'
   and s.sid <> sys_context('USERENV', 'SID')
 order by s.wait_class, s.module;
