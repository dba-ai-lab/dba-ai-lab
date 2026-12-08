-- My own reference queries, to cross-check what the AI said.
--   Get-Content reference\check.sql | docker exec -i oracle-free sqlplus -s / as sysdba
-- DBA_INDEX_USAGE is flushed about every 15 minutes: run this 15+ minutes after the app started.
alter session set container = FREEPDB1;
set lines 220 pages 200
col index_name for a26
col table_name for a20
col segment_name for a26
col cols for a30

prompt == index usage (DBA_INDEX_USAGE, tracking = ALL in this lab)
select i.table_name, i.index_name, i.uniqueness,
       (select listagg(column_name, ',') within group (order by column_position)
          from dba_ind_columns c where c.index_owner = i.owner and c.index_name = i.index_name) cols,
       nvl(u.total_access_count, 0) accesses, u.last_used
from dba_indexes i
left join dba_index_usage u on u.owner = i.owner and u.name = i.index_name
where i.owner = 'HOTELAPP'
order by accesses, i.table_name;

prompt == tracking status
select index_stats_enabled, index_stats_collection_type, last_flush_time from v$index_usage_info;

prompt == FK columns and the indexes that cover them
select c.table_name, c.constraint_name, cc.column_name
from dba_constraints c join dba_cons_columns cc on cc.owner = c.owner and cc.constraint_name = c.constraint_name
where c.owner = 'HOTELAPP' and c.constraint_type = 'R';

prompt == segment sizes
select segment_name, segment_type, round(bytes/1024/1024, 1) mb
from dba_segments where owner = 'HOTELAPP' order by bytes desc;

prompt == heat map (live)
select h.object_name, h.track_time, h.segment_write, h.segment_read, h.full_scan, h.lookup_scan
from v$heat_map_segment h join dba_objects o on o.object_id = h.obj#
where o.owner = 'HOTELAPP' order by h.object_name;

prompt == segment statistics since startup
select object_name, statistic_name, value
from v$segment_statistics
where owner = 'HOTELAPP' and statistic_name in ('logical reads', 'db block changes') and value > 0
order by object_name, statistic_name;

prompt == table modifications since last stats
exec dbms_stats.flush_database_monitoring_info
select table_name, inserts, updates, deletes, timestamp from dba_tab_modifications where table_owner = 'HOTELAPP';
exit
