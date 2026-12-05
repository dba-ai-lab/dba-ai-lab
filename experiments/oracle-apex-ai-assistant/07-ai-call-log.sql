-- 07-ai-call-log.sql: every AI call, with the tokens it used
-- Run as WATERLAB (sees its own workspace) or as SYS with apex_260200.apex_webservice_log.
set lines 220 pages 100 feedback off
column apex_or_db_user format a14
select to_char(request_date, 'YYYY-MM-DD HH24:MI:SS') as at_time,
       apex_or_db_user, status_code,
       content_length     as request_bytes,
       ai_tokens_consumed as tokens
  from apex_webservice_log
 where ai_remote_server_id is not null
 order by request_date;
exit
