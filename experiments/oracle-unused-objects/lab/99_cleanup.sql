-- Remove the lab schema. Stops running app sessions first.
--   Get-Content lab\99_cleanup.sql | docker exec -i oracle-free sqlplus -s / as sysdba
alter session set container = FREEPDB1;
begin
  for s in (select sid, serial# from v$session where module = 'HOTEL_WEB') loop
    execute immediate 'alter system kill session ''' || s.sid || ',' || s.serial# || ''' immediate';
  end loop;
end;
/
drop user hotelapp cascade;
exit
