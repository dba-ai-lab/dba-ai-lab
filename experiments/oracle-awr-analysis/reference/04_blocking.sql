-- Live: who blocks whom, and on which table (row lock waits).

select w.sid waiter, w.module waiter_module, w.event,
       w.seconds_in_wait secs,
       b.sid blocker, b.module blocker_module, b.status blocker_status,
       o.object_name locked_table
  from v$session w
  join v$session b on b.sid = w.blocking_session
  left join dba_objects o on o.object_id = w.row_wait_obj#
 where w.blocking_session is not null;
