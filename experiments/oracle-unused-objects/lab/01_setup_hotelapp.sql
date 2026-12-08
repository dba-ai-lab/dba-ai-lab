-- Unused objects lab: HOTELAPP, a small hotel booking app with the junk real schemas collect.
-- Run as SYSDBA (it switches to FREEPDB1 itself):
--   Get-Content lab\01_setup_hotelapp.sql | docker exec -i oracle-free sqlplus -s / as sysdba
-- All data is synthetic. Remove everything with lab\99_cleanup.sql.
alter session set container = FREEPDB1;
whenever sqlerror continue
drop user hotelapp cascade;
whenever sqlerror exit failure
-- schema-only account: nobody can log in as HOTELAPP, so there is no password to manage
create user hotelapp no authentication default tablespace users quota unlimited on users;

alter session set current_schema = hotelapp;
exec dbms_random.seed(20261128)

-- ---------------------------------------------------------------- live app tables
create table guests (
  guest_id    number primary key,
  first_name  varchar2(40) not null,
  last_name   varchar2(40) not null,
  email       varchar2(120) not null,
  country     varchar2(2),
  created_at  date default sysdate,
  constraint guests_email_uk unique (email));

insert /*+ append */ into guests
select level, initcap(dbms_random.string('l', 6)), initcap(dbms_random.string('l', 8)),
       'guest' || level || '@mail.test',
       case mod(level, 7) when 0 then 'DE' when 1 then 'TR' when 2 then 'NL' when 3 then 'GB'
                          when 4 then 'FR' when 5 then 'ES' else 'IT' end,
       date '2022-01-01' + mod(level, 1400)
from dual connect by level <= 60000;
commit;

create table rooms (
  room_id    number primary key,
  hotel_code varchar2(6) not null,
  room_type  varchar2(12) not null,
  floor_no   number(3));

insert into rooms
select level, 'HTL' || lpad(mod(level, 12) + 1, 2, '0'),
       case mod(level, 4) when 0 then 'SINGLE' when 1 then 'DOUBLE' when 2 then 'FAMILY' else 'SUITE' end,
       mod(level, 9) + 1
from dual connect by level <= 1800;
commit;

create table bookings (
  booking_id number primary key,
  guest_id   number not null references guests,
  room_id    number not null references rooms,
  check_in   date not null,
  check_out  date not null,
  status     varchar2(10) not null,
  channel    varchar2(12) not null,
  created_by varchar2(30) not null,
  amount     number(10,2));

insert /*+ append */ into bookings
select level,
       trunc(dbms_random.value(1, 60001)),
       trunc(dbms_random.value(1, 1801)),
       date '2024-01-01' + trunc(dbms_random.value(0, 1100)),
       date '2024-01-01' + trunc(dbms_random.value(0, 1100)) + 3,
       case when mod(level, 20) = 0 then 'CANCELLED' when mod(level, 3) = 0 then 'CONFIRMED' else 'COMPLETED' end,
       case mod(level, 5) when 0 then 'WEB' when 1 then 'APP' when 2 then 'PARTNER' when 3 then 'PHONE' else 'DESK' end,
       'USR' || mod(level, 40),
       round(dbms_random.value(80, 900), 2)
from dual connect by level <= 450000;
commit;
update bookings set check_out = check_in + 1 + mod(booking_id, 6);
commit;

create table invoices (
  invoice_id number primary key,
  booking_id number not null references bookings,
  issued_at  date not null,
  total      number(10,2) not null,
  paid_flag  char(1) default 'N' not null);

insert /*+ append */ into invoices
select booking_id, booking_id, check_out, amount, case when mod(booking_id, 9) = 0 then 'N' else 'Y' end
from bookings where status <> 'CANCELLED';
commit;

create table room_rates (
  rate_id    number primary key,
  room_type  varchar2(12) not null,
  valid_from date not null,
  valid_to   date not null,
  price      number(8,2) not null);

insert into room_rates
select level,
       case mod(level, 4) when 0 then 'SINGLE' when 1 then 'DOUBLE' when 2 then 'FAMILY' else 'SUITE' end,
       date '2024-01-01' + trunc((level - 1) / 4) * 7,
       date '2024-01-01' + trunc((level - 1) / 4) * 7 + 6,
       round(dbms_random.value(70, 650), 2)
from dual connect by level <= 640;
commit;

-- write-only log: the app inserts here, nobody ever reads it
create table channel_sync_log (
  log_id    number generated always as identity primary key,
  channel   varchar2(12),
  payload   varchar2(400),
  logged_at timestamp default systimestamp);

-- ---------------------------------------------------------------- leftovers (nobody uses them)
create table bookings_2019_bkp as
select booking_id, guest_id, room_id, check_in - 1800 check_in, check_out - 1800 check_out, status, channel, amount
from bookings where booking_id <= 120000;

create table guests_old as
select guest_id, first_name, last_name, email, country, created_at - 2000 created_at from guests where guest_id <= 40000;

create table tmp_rate_import (
  line_no number, raw_line varchar2(200), imported_at date);
insert into tmp_rate_import
select level, 'SUITE;' || to_char(date '2021-03-01' + level, 'YYYY-MM-DD') || ';' || (300 + mod(level, 90)), date '2021-03-14'
from dual connect by level <= 5000;
commit;

create table promo_codes (
  code varchar2(20) primary key, discount_pct number(3), valid_until date);
insert into promo_codes
select 'SUMMER' || level, 10 + mod(level, 3) * 5, date '2022-09-30' from dual connect by level <= 300;
commit;

-- ---------------------------------------------------------------- indexes
-- used: guest history
create index bookings_guest_ix        on bookings (guest_id);
-- used: availability
create index bookings_room_checkin_ix on bookings (room_id, check_in);
-- redundant: same leading column
create index bookings_room_ix         on bookings (room_id);
-- 3 values, nobody filters on it
create index bookings_status_ix       on bookings (status);
-- old admin screen, removed
create index bookings_created_by_ix   on bookings (created_by);
-- supports the FK to BOOKINGS
create index invoices_booking_ix      on invoices (booking_id);
-- used: dunning list
create index invoices_unpaid_ix       on invoices (paid_flag, issued_at);
-- old search page
create index guests_name_ix           on guests (last_name, first_name);
-- month-end pricing job only
create index room_rates_valid_ix      on room_rates (room_type, valid_from);
-- index on a dead backup table
create index bkp2019_guest_ix         on bookings_2019_bkp (guest_id);

begin
  dbms_stats.gather_schema_stats('HOTELAPP');
end;
/

prompt HOTELAPP ready
exit
