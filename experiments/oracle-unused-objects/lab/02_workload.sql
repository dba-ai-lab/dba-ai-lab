-- HOTELAPP app workload: the queries the app runs, in one procedure.
--   Get-Content lab\02_workload.sql | docker exec -i oracle-free sqlplus -s / as sysdba
-- Start it with lab\04_start_app.sql (3 sessions as scheduler jobs).
alter session set container = FREEPDB1;
alter session set current_schema = hotelapp;
create sequence bookings_seq start with 1000001 cache 100;

create or replace procedure run_app(p_minutes number) as
  l_end    date := sysdate + p_minutes / 1440;
  l_guest  number;
  l_room   number;
  l_day    date;
  l_cnt    number;
  l_id     number;
  l_email  varchar2(120);
  l_price  number;
begin
  dbms_application_info.set_module('HOTEL_WEB', 'loop');
  while sysdate < l_end loop
    l_guest := trunc(dbms_random.value(1, 60001));
    l_room  := trunc(dbms_random.value(1, 1801));
    l_day   := date '2024-01-01' + trunc(dbms_random.value(0, 1100));

    -- login by email
    l_email := 'guest' || l_guest || '@mail.test';
    select guest_id into l_id from guests where email = l_email;

    -- my bookings page
    select count(*), nvl(sum(amount), 0) into l_cnt, l_price from bookings where guest_id = l_guest;

    -- room availability
    select count(*) into l_cnt from bookings
     where room_id = l_room and check_in between l_day - 7 and l_day + 7;

    -- current rate for a room type (small table, full scan is fine)
    select max(price) into l_price from room_rates
     where l_day between valid_from and valid_to;

    -- dunning list for one day
    select count(*) into l_cnt from invoices
     where paid_flag = 'N' and issued_at between l_day and l_day + 1;

    -- channel manager ping (written, never read)
    insert into channel_sync_log (channel, payload) values ('PARTNER', 'sync room ' || l_room || ' day ' || to_char(l_day, 'YYYY-MM-DD'));

    -- every 5th loop: a new booking + invoice
    if mod(l_guest, 5) = 0 then
      l_id := bookings_seq.nextval;
      insert into bookings values (l_id, l_guest, l_room, l_day, l_day + 2, 'CONFIRMED', 'WEB', 'HOTEL_WEB', 240);
      insert into invoices values (l_id, l_id, l_day + 2, 240, 'N');
    end if;

    -- every 7th loop: a payment comes in
    if mod(l_guest, 7) = 0 then
      update invoices set paid_flag = 'Y' where invoice_id = l_guest * 3;
    end if;

    commit;
    dbms_session.sleep(0.01);
  end loop;
end;
/
show errors
exit
