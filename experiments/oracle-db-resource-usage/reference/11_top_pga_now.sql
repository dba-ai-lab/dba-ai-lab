-- Which sessions hold the most PGA memory right now?
set feedback off pagesize 100 linesize 220
prompt === Top PGA sessions right now (V$PROCESS + V$SESSION) ===
select s.sid, s.username, s.module, s.action, s.sql_id,
       round(p.pga_used_mem  / 1024 / 1024, 1) as pga_used_mb,
       round(p.pga_alloc_mem / 1024 / 1024, 1) as pga_alloc_mb,
       round(p.pga_max_mem   / 1024 / 1024, 1) as pga_max_mb
from   v$session s
join   v$process p on p.addr = s.paddr
where  s.type = 'USER'
order  by p.pga_alloc_mem desc
fetch first 8 rows only;

prompt
prompt === Active work areas: sorts and hash joins in memory or on temp (V$SQL_WORKAREA_ACTIVE) ===
select w.sid, s.module, w.sql_id, w.operation_type,
       round(w.actual_mem_used / 1024 / 1024, 1) as mem_mb,
       round(nvl(w.tempseg_size, 0) / 1024 / 1024, 1) as temp_mb,
       w.number_passes as passes
from   v$sql_workarea_active w
join   v$session s on s.sid = w.sid
order  by w.actual_mem_used desc
fetch first 6 rows only;

prompt
prompt === Instance PGA overview (V$PGASTAT) ===
select name, round(value / 1024 / 1024) as mb
from   v$pgastat
where  name in ('total PGA allocated',
                'total PGA inuse', 'maximum PGA allocated', 'total PGA used for auto workareas');
