-- Separate lab user AWRDEMO in FREEPDB1 plus its tables. Run as SYSDBA through lab/setup.sh.
-- The password comes in as &1 (setup.sh generates a random one), so none is stored in this repo.
-- Never touches SYSTEM-owned objects or existing data.
set verify off
whenever sqlerror continue
alter session set container = FREEPDB1;
drop user awrdemo cascade;
whenever sqlerror exit failure
create user awrdemo identified by "&1" default tablespace users quota unlimited on users;
grant create session, create table, create procedure, create sequence to awrdemo;
grant select on v_$mystat to awrdemo;

alter session set current_schema = awrdemo;

-- Orders table without an index on CUSTOMER_ID (deliberate: full scans for the demo).
create table awrdemo.orders (
  order_id     number primary key,
  customer_id  number not null,
  order_date   date   not null,
  status       varchar2(10),
  amount       number(12,2),
  note         varchar2(200)
);

insert /*+ append */ into awrdemo.orders
select level,
       mod(level, 50000) + 1,
       date '2024-01-01' + mod(level, 900),
       case mod(level, 4) when 0 then 'NEW' when 1 then 'PAID' when 2 then 'SHIPPED' else 'CLOSED' end,
       round(dbms_random.value(5, 5000), 2),
       rpad('x', 150, 'x')
from dual connect by level <= 1000000;
commit;

create table awrdemo.customers as
select level customer_id, 'Customer '||level name,
       case mod(level,5) when 0 then 'DE' when 1 then 'TR' when 2 then 'US' when 3 then 'FR' else 'ES' end country
from dual connect by level <= 50000;
alter table awrdemo.customers add primary key (customer_id);

create table awrdemo.audit_log (id number, logged_at timestamp, msg varchar2(100));
create sequence awrdemo.audit_seq cache 20;

exec dbms_stats.gather_schema_stats('AWRDEMO')

select table_name, num_rows, blocks from dba_tables where owner = 'AWRDEMO' order by 1;
exit
