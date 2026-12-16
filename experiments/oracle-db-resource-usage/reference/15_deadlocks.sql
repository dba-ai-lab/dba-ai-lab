-- Did we have deadlocks? (ORA-00060 in the alert log)
set feedback off pagesize 100 linesize 220
prompt === Deadlocks in the last 7 days (V$DIAG_ALERT_EXT) ===
select to_char(originating_timestamp, 'YYYY-MM-DD HH24:MI:SS') as alert_time,
       substr(message_text, 1, instr(message_text, '.') - 1) as message,
       regexp_substr(message_text, '[^/ ]+\.trc') as trace_file
from   v$diag_alert_ext
where  originating_timestamp > systimestamp - interval '7' day
and    message_text like '%ORA-00060%'
order  by originating_timestamp desc
fetch first 8 rows only;

prompt
prompt === Deadlocks per day ===
select to_char(trunc(originating_timestamp), 'YYYY-MM-DD') as day, count(*) as deadlocks
from   v$diag_alert_ext
where  originating_timestamp > systimestamp - interval '7' day
and    message_text like '%ORA-00060%'
group  by trunc(originating_timestamp)
order  by 1;

prompt
prompt === Deadlock counter since startup (V$SYSSTAT) ===
select name, value from v$sysstat where name = 'enqueue deadlocks';
