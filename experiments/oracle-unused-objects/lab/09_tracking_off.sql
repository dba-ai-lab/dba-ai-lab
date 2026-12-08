-- Put the lab settings back after the test.
--   Get-Content lab\09_tracking_off.sql | docker exec -i oracle-free sqlplus -s / as sysdba
alter session set container = FREEPDB1;
alter system set "_iut_stat_collection_type" = SAMPLED scope = memory;
alter system set heat_map = off scope = memory;
select index_stats_enabled, index_stats_collection_type from v$index_usage_info;
exit
