-- 03-waterlab.sql: WATERLAB, a small city water utility schema for the APEX AI Assistant test.
-- 8 districts, about 5,000 meters, 60 daily CUMULATIVE readings per meter (ending yesterday 06:00),
-- 312 leak tickets, and a small billing package with a slow date filter on purpose.
-- Run as SYS. The password is asked for (hidden) and never stored:
--   docker cp . oracle-free:/tmp/apexai   (once, from this folder)
--   docker exec -it oracle-free sqlplus / as sysdba @/tmp/apexai/03-waterlab.sql
set verify off feedback off
whenever sqlerror exit failure
accept waterlab_pw char prompt 'Password for the new WATERLAB user: ' hide
alter session set container = FREEPDB1;

create user waterlab identified by "&waterlab_pw"
  default tablespace users temporary tablespace temp quota unlimited on users;
grant create session, create table, create view, create sequence, create procedure,
      create trigger, create type, create synonym to waterlab;

create table waterlab.districts (
  district_id   number primary key,
  district_name varchar2(40) not null,
  population    number
);

create table waterlab.crews (
  crew_id   number primary key,
  crew_name varchar2(40) not null,
  shift     varchar2(10) check (shift in ('DAY','NIGHT'))
);

create table waterlab.meters (
  meter_id     number primary key,
  district_id  number not null references waterlab.districts,
  address_code varchar2(20) not null,
  meter_type   varchar2(3) check (meter_type in ('RES','COM','IND')),
  installed_on date
);

create table waterlab.meter_readings (
  reading_id number generated always as identity primary key,
  meter_id   number not null references waterlab.meters,
  read_at    date   not null,
  m3_total   number(12,3) not null
);
create index waterlab.meter_readings_meter_ix on waterlab.meter_readings (meter_id, read_at);

create table waterlab.leak_tickets (
  ticket_id   number primary key,
  district_id number not null references waterlab.districts,
  crew_id     number references waterlab.crews,
  opened_at   date not null,
  closed_at   date,
  severity    varchar2(6) check (severity in ('LOW','MEDIUM','HIGH')),
  status      varchar2(8) check (status in ('OPEN','ASSIGNED','CLOSED')),
  est_loss_m3 number(10,1)
);

insert into waterlab.districts values (1, 'Old Harbour',     41200);
insert into waterlab.districts values (2, 'Mill Quarter',    28750);
insert into waterlab.districts values (3, 'North Terraces',  35900);
insert into waterlab.districts values (4, 'Station Fields',  22400);
insert into waterlab.districts values (5, 'Lindenhof',       30650);
insert into waterlab.districts values (6, 'Quarry Hill',     12800);
insert into waterlab.districts values (7, 'Canal Park',      26300);
insert into waterlab.districts values (8, 'East Industrial',  4100);

insert into waterlab.crews values (11, 'Crew Kestrel', 'DAY');
insert into waterlab.crews values (12, 'Crew Heron',   'DAY');
insert into waterlab.crews values (13, 'Crew Otter',   'NIGHT');
insert into waterlab.crews values (14, 'Crew Badger',  'DAY');
insert into waterlab.crews values (15, 'Crew Lynx',    'NIGHT');

alter session set current_schema = WATERLAB;

-- seeded random data: the same counts on every run
exec dbms_random.seed(20261202)

-- meters per district roughly follow population
insert into meters (meter_id, district_id, address_code, meter_type, installed_on)
select 10000 + rownum, district_id,
       'WM-' || district_id || '-' || lpad(rownum, 5, '0'),
       case when district_id = 8 then case when dbms_random.value < 0.55 then 'IND' else 'COM' end
            when dbms_random.value < 0.04 then 'IND'
            when dbms_random.value < 0.16 then 'COM' else 'RES' end,
       date '2016-01-01' + trunc(dbms_random.value(0, 3500))
  from districts d
  cross join lateral (select level n from dual connect by level <= round(d.population / 40));

-- 60 daily cumulative readings per meter, ending yesterday 06:00
declare
  v_total number; v_base number; v_day number; v_dist number;
begin
  for m in (select meter_id, meter_type, district_id from meters) loop
    v_total := round(dbms_random.value(50, 4000), 3);
    v_base  := case m.meter_type when 'IND' then dbms_random.value(6, 14)
                                 when 'COM' then dbms_random.value(1.2, 3.8)
                                 else dbms_random.value(0.25, 0.65) end;
    v_dist  := case m.district_id when 1 then 1.05 when 2 then 0.92 when 3 then 1.10 when 4 then 0.88
                                  when 5 then 1.00 when 6 then 0.95 when 7 then 1.02 else 1.0 end;
    for d in 1 .. 60 loop
      v_day := v_base * v_dist * dbms_random.value(0.7, 1.3)
               * case when to_char(trunc(sysdate) - 61 + d, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') in ('SAT','SUN')
                      then 1.12 else 1 end
               -- Quarry Hill: a hidden leak in the last 12 days
               * case when m.district_id = 6 and d > 48 then 1.85 else 1 end;
      v_total := v_total + v_day;
      insert into meter_readings (meter_id, read_at, m3_total)
      values (m.meter_id, trunc(sysdate) - 61 + d + 6/24, round(v_total, 3));
    end loop;
  end loop;
  commit;
end;
/

-- 312 leak tickets over the last 120 days
insert into leak_tickets (ticket_id, district_id, crew_id, opened_at, closed_at, severity, status, est_loss_m3)
select 50000 + level,
       case when dbms_random.value < 0.22 then 6 else trunc(dbms_random.value(1, 9)) end,
       11 + trunc(dbms_random.value(0, 5)),
       trunc(sysdate) - dbms_random.value(0, 120),
       null,
       case when dbms_random.value < 0.12 then 'HIGH' when dbms_random.value < 0.4 then 'MEDIUM' else 'LOW' end,
       'CLOSED',
       round(dbms_random.value(2, 180), 1)
  from dual connect by level <= 312;

update leak_tickets
   set closed_at = least(opened_at + dbms_random.value(0.2, 6), sysdate - 1/24);
-- the newest tickets are still open or assigned
update leak_tickets
   set status = case when dbms_random.value < 0.35 then 'OPEN' else 'ASSIGNED' end,
       closed_at = null
 where opened_at > sysdate - 9 and dbms_random.value < 0.7;
update leak_tickets set crew_id = null where status = 'OPEN';
commit;


-- a small billing package, with a slow date filter on purpose (used for Explain / Improve)
create or replace package waterlab.water_billing as
  function usage_m3 (p_meter_id number, p_month varchar2) return number;
end water_billing;
/
create or replace package body waterlab.water_billing as
  function usage_m3 (p_meter_id number, p_month varchar2) return number is
    v_min number;
    v_max number;
  begin
    select min(m3_total), max(m3_total)
      into v_min, v_max
      from waterlab.meter_readings
     where meter_id = p_meter_id
       and to_char(read_at, 'YYYY-MM') = p_month;
    return nvl(v_max - v_min, 0);
  end usage_m3;
end water_billing;
/

begin
  dbms_stats.gather_schema_stats('WATERLAB');
end;
/
select (select count(*) from waterlab.districts) districts, (select count(*) from waterlab.meters) meters,
       (select count(*) from waterlab.meter_readings) readings, (select count(*) from waterlab.leak_tickets) tickets
  from dual;
exit
