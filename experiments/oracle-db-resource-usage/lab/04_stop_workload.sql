-- stop the demo workload (disconnects only RUDEMO sessions; skips ones already marked).
alter session set container = FREEPDB1;
begin
  for s in (select sid, serial# from v$session where username = 'RUDEMO') loop
    begin
      execute immediate 'alter system disconnect session '''||s.sid||','||s.serial#||''' immediate';
    exception when others then null;
    end;
  end loop;
end;
/
exit
