-- Who fills the SGA (shared pool) right now?
set feedback off pagesize 100 linesize 220
prompt === SGA components (V$SGAINFO) ===
select name, round(bytes / 1024 / 1024) as mb, resizeable
from   v$sgainfo
where  name in ('Buffer Cache Size', 'Shared Pool Size', 'Large Pool Size', 'Java Pool Size',
                'Streams Pool Size', 'Redo Buffers', 'Fixed SGA Size', 'Maximum SGA Size', 'Free SGA Memory Available')
order  by bytes desc;

prompt
prompt === Shared pool: SQL that looks the same but is parsed again and again (V$SQLAREA) ===
select max(module) as module,
       count(*)    as cursors,
       round(sum(sharable_mem) / 1024 / 1024, 1) as sharable_mb,
       sum(executions) as executions,
       substr(max(sql_text), 1, 52) as sample_sql_text
from   v$sqlarea
where  force_matching_signature <> 0
group  by force_matching_signature
order  by sum(sharable_mem) desc
fetch first 6 rows only;

prompt
prompt === Sessions that use the SGA hardest: buffer cache reads and hard parses (V$SESSTAT) ===
select s.sid, s.username, s.module, s.action,
       round(st.logical_reads / 1e6, 1) as logical_reads_m,
       st.hard_parses,
       round(st.uga_mb, 1) as uga_mb
from  (select sid,
              sum(decode(n.name, 'session logical reads', x.value)) as logical_reads,
              sum(decode(n.name, 'parse count (hard)',    x.value)) as hard_parses,
              sum(decode(n.name, 'session uga memory',    x.value)) / 1024 / 1024 as uga_mb
       from   v$sesstat x join v$statname n on n.statistic# = x.statistic#
       where  n.name in ('session logical reads', 'parse count (hard)', 'session uga memory')
       group  by sid) st
join   v$session s on s.sid = st.sid
where  s.type = 'USER'
order  by st.logical_reads desc
fetch first 8 rows only;
