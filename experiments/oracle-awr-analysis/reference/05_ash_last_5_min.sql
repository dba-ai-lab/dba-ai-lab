-- ASH, last 5 minutes: share of active time per event (1 sample = 1 second of one active session).

select nvl(event, 'ON CPU') activity, wait_class,
       count(*) ash_samples,
       round(100 * ratio_to_report(count(*)) over (), 1) pct
  from v$active_session_history
 where sample_time > sysdate - interval '5' minute
   and session_type = 'FOREGROUND'
 group by nvl(event, 'ON CPU'), wait_class
 order by ash_samples desc
 fetch first 8 rows only;
