-- Three laps, one query: the SQL behind the "One query. Three laps." Short, run for real.
-- Oracle 19c / 23ai / 26ai. Run in a scratch schema: it creates LAP_TELEMETRY and drops it at the end.
-- sqlplus or SQLcl:  @three-laps.sql
-- Needs CREATE TABLE, some quota (~500 MB), and SELECT on V$SQL / V$SQL_PLAN_STATISTICS_ALL
-- (or SELECT_CATALOG_ROLE) for DBMS_XPLAN.DISPLAY_CURSOR.

set echo on feedback on lines 200 pages 200 serveroutput off timing off trimspool on

-- 0. The table: 4.8M laps over 365 race days of 2026, about 13,150 rows a day.
--    The day is scattered over the table (mod(n * 7919, 365)), so one day's rows sit in blocks all over the segment.
create table lap_telemetry (
  lap_id     number        not null,
  race_date  date          not null,
  driver_id  number(3)     not null,
  lap_no     number(4)     not null,
  lap_ms     number(7)     not null,
  sector_csv varchar2(60)
);

insert /*+ append */ into lap_telemetry
select n,
       date '2026-01-01' + mod(n * 7919, 365),
       mod(trunc(n / 7), 20) + 1,
       mod(trunc(n / 20), 70) + 1,
       80000 + mod(n * 37, 15000),
       rpad('S1:' || mod(n, 997) || ';S2:' || mod(n, 991) || ';S3:' || mod(n, 983), 60, '.')
from (select rownum n
      from   (select 1 from dual connect by level <= 2400),
             (select 1 from dual connect by level <= 2000));
commit;

select count(*) total_rows, count(distinct race_date) race_days from lap_telemetry;

-- ---------------------------------------------------------------- LAP 1: no index, no partitions
set timing on
select /*+ gather_plan_statistics lap1 */ driver_id, min(lap_ms) best_lap
from   lap_telemetry
where  race_date = date '2026-11-29'
group  by driver_id;
set timing off
select * from table(dbms_xplan.display_cursor(format => 'ALLSTATS LAST'));

-- ---------------------------------------------------------------- PIT STOP 1: fresh stats and an index
exec dbms_stats.gather_table_stats(user, 'LAP_TELEMETRY')
create index telem_date_ix on lap_telemetry (race_date);

-- ---------------------------------------------------------------- LAP 2
set timing on
select /*+ gather_plan_statistics lap2 */ driver_id, min(lap_ms) best_lap
from   lap_telemetry
where  race_date = date '2026-11-29'
group  by driver_id;
set timing off
select * from table(dbms_xplan.display_cursor(format => 'ALLSTATS LAST'));

select index_name, clustering_factor, leaf_blocks from user_indexes where index_name = 'TELEM_DATE_IX';
select blocks as table_blocks from user_tables where table_name = 'LAP_TELEMETRY';

-- ---------------------------------------------------------------- PIT STOP 2: one partition per day, online
alter table lap_telemetry modify
  partition by range (race_date) interval (numtodsinterval(1, 'DAY'))
  (partition p0 values less than (date '2026-01-01'))
  online;
exec dbms_stats.gather_table_stats(user, 'LAP_TELEMETRY')

select count(*) as partition_count from user_tab_partitions where table_name = 'LAP_TELEMETRY';
select index_name, partitioned from user_indexes where table_name = 'LAP_TELEMETRY';

-- ---------------------------------------------------------------- LAP 3
set timing on
select /*+ gather_plan_statistics lap3 */ driver_id, min(lap_ms) best_lap
from   lap_telemetry
where  race_date = date '2026-11-29'
group  by driver_id;
set timing off
select * from table(dbms_xplan.display_cursor(format => 'ALLSTATS LAST +PARTITION'));

-- ---------------------------------------------------------------- clean up
drop table lap_telemetry purge;
