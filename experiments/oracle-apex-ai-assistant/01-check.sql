-- 01-check.sql: is this database ready for APEX 26.2?
-- Run as SYS in CDB$ROOT:  docker exec -it oracle-free sqlplus -s / as sysdba @/tmp/apexai/01-check.sql
-- APEX 26.2 wants 19c RU 19.18+ or 26ai 23.26.0+, SGA >= 1200 MB, PGA >= 300 MB.
set lines 200 pages 100 feedback off
column banner_full format a90
select banner_full from v$version;
-- in CDB$ROOT; inside the PDB sga_target shows 0
show parameter sga_target
show parameter pga_aggregate_target
select name, open_mode from v$pdbs;
alter session set container = FREEPDB1;
column comp_id format a8
column version format a14
select comp_id, version, status from dba_registry where comp_id in ('APEX','XDB');
select username from dba_users where username like 'APEX%' or username like 'ORDS%' order by 1;
exit
