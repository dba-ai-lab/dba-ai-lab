-- Lab only: count EVERY index access instead of sampling, and switch Heat Map on.
-- "_iut_stat_collection_type" is an undocumented parameter. Never set underscore parameters
-- on a real system unless Oracle Support tells you to. Both settings are memory-only and
-- lab\09_tracking_off.sql puts them back.
--   Get-Content lab\03_tracking_on.sql | docker exec -i oracle-free sqlplus -s / as sysdba
alter session set container = FREEPDB1;
alter system set "_iut_stat_collection_type" = ALL scope = memory;
alter system set heat_map = on scope = memory;

-- index_stats_collection_type: 0 = ALL, 1 = SAMPLED
select index_stats_enabled, index_stats_collection_type from v$index_usage_info;
exit
