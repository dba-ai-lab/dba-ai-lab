-- Lab scenario for the morning check agent: city parking payments app (PARKSYS) in FREEPDB1.
-- Run as SYSDBA. Creates real problems for the agent to find.
whenever sqlerror continue
alter session set container = FREEPDB1;

create tablespace park_data datafile '/opt/oracle/oradata/FREE/FREEPDB1/park_data01.dbf'
  size 64m autoextend off;

create user parksys identified by "Park_Lab_2026" default tablespace park_data quota unlimited on park_data;
grant create session, create table, create procedure, create job, create view to parksys;

-- read-only monitoring account used by the agent (least privilege)
create user dba_morning identified by "Morning_Check_26";
grant create session, select_catalog_role to dba_morning;
grant select on sys.v_$diag_alert_ext to dba_morning;  -- not part of SELECT_CATALOG_ROLE

alter session set current_schema = parksys;

create table zones (zone_id number primary key, zone_name varchar2(40), hourly_rate number(6,2));
create table meters (meter_id number primary key, zone_id number references zones, street varchar2(60), status varchar2(12));
create table payments (
  payment_id number primary key, meter_id number, plate varchar2(12),
  paid_at date, minutes number, amount_eur number(8,2), channel varchar2(10), card_ref varchar2(24));

insert into zones select level, 'Zone '||chr(64+level), 1.20 + level*0.35 from dual connect by level <= 8;
insert into meters select level, mod(level,8)+1, 'Street '||level, 'ACTIVE' from dual connect by level <= 640;
commit;

-- fill the payments table until PARK_DATA is close to full
declare
  v_used number;
begin
  for b in 0 .. 40 loop
    insert into payments
    select b*20000 + level, mod(level*7, 640)+1,
           'NL-'||to_char(mod(level*7919, 99999),'FM00000'),
           date '2026-06-01' + (b*20000 + level)/4200,
           15 + mod(level, 8)*15, round((15 + mod(level, 8)*15)/60 * 2.4, 2),
           case mod(level,3) when 0 then 'APP' when 1 then 'CARD' else 'SMS' end,
           'tok_'||substr(rawtohex(standard_hash(to_char(b*20000+level),'MD5')),1,16)
    from dual connect by level <= 20000;
    commit;
    select sum(bytes) into v_used from dba_segments where tablespace_name = 'PARK_DATA';
    exit when v_used > 0.88 * 64 * 1024 * 1024;
  end loop;
exception when others then
  dbms_output.put_line('stopped at batch: '||sqlerrm);
end;
/
exec dbms_stats.gather_table_stats('PARKSYS','PAYMENTS')

-- billing package used by the nightly settlement job
create or replace package park_billing as
  procedure settle_day(p_day date);
end;
/
create or replace package body park_billing as
  procedure settle_day(p_day date) is
    v_total number;
  begin
    select sum(amount_eur) into v_total from payments
     where paid_at >= p_day and paid_at < p_day + 1 and channel in ('APP','CARD','SMS');
    insert into payments_settled (settle_day, total_eur, card_count)
    select p_day, v_total, count(card_ref) from payments where paid_at >= p_day and paid_at < p_day + 1;
    commit;
  end;
end;
/
create table payments_settled (settle_day date, total_eur number, card_count number);
alter package park_billing compile body;
