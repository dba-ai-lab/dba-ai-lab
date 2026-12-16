-- Separate lab user RUDEMO in FREEPDB1 plus its tables. Run as SYSDBA through lab/setup.sh.
-- The password comes in as &1 (setup.sh generates a random one), so none is stored in this repo.
set verify off
whenever sqlerror continue
alter session set container = FREEPDB1;
drop user rudemo cascade;
whenever sqlerror exit failure
create user rudemo identified by "&1" default tablespace users quota unlimited on users;
grant create session, create table, create procedure, create sequence to rudemo;

-- Big table for I/O and memory work (about 1.5M rows, ~350 MB).
create table rudemo.sales (
  sale_id     number primary key,
  customer_id number not null,
  product_id  number not null,
  sale_date   date   not null,
  region      varchar2(10),
  amount      number(12,2),
  pad         varchar2(200)
);
insert /*+ append */ into rudemo.sales
select level, mod(level, 80000) + 1, mod(level, 2000) + 1, date '2025-01-01' + mod(level, 690),
       case mod(level,5) when 0 then 'EMEA' when 1 then 'APAC' when 2 then 'AMER' when 3 then 'LATAM' else 'MEA' end,
       round(dbms_random.value(1, 9000), 2), rpad('x', 190, 'x')
from dual connect by level <= 1500000;
commit;

-- Small cached table for CPU-heavy SQL.
create table rudemo.products as
select level product_id, 'Product '||level name, mod(level, 40) category_id, round(dbms_random.value(1,500),2) price
from dual connect by level <= 2000;
alter table rudemo.products add primary key (product_id);

-- Accounts for row locks and deadlocks.
create table rudemo.accounts as
select level account_id, 'ACC-'||lpad(level,5,'0') account_no, 10000 balance from dual connect by level <= 100;
alter table rudemo.accounts add primary key (account_id);

create table rudemo.order_events (id number, created_at timestamp, msg varchar2(100));
create sequence rudemo.event_seq cache 20;

exec dbms_stats.gather_schema_stats('RUDEMO')
select table_name, num_rows, blocks from dba_tables where owner = 'RUDEMO' order by 1;
exit
