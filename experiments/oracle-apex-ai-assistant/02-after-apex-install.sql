-- 02-after-apex-install.sql: the DBA steps after apexins.sql
-- Run as SYS in CDB$ROOT:  docker exec -it oracle-free sqlplus -s / as sysdba @/tmp/apexai/02-after-apex-install.sql
set lines 200 pages 100 feedback off serveroutput on
whenever sqlerror exit failure
alter session set container = FREEPDB1;

-- 1. Which APEX schema owns the engine? (APEX_260200 for 26.2)
column version_no format a10
select version_no, api_compatibility from apex_release;
select username, account_status from dba_users where username like 'APEX_2%';

-- 2. Static files from the Oracle CDN, so ORDS needs no images folder
begin
  for c1 in (select version_no from apex_release) loop
    apex_instance_admin.set_parameter(
      p_parameter => 'IMAGE_PREFIX',
      p_value     => 'https://static.oracle.com/cdn/apex/' || c1.version_no || '/');
  end loop;
  commit;
end;
/

-- 3. Let the APEX engine call the local LLM, and only that host and port.
--    The docs example uses host => '*'. One host and one port is enough.
begin
  dbms_network_acl_admin.append_host_ace(
    host       => 'host.docker.internal',
    lower_port => 11434,
    upper_port => 11434,
    ace        => xs$ace_type(privilege_list => xs$name_list('connect'),
                              principal_name => apex_application.g_flow_schema_owner,
                              principal_type => xs_acl.ptype_db));
end;
/

-- 4. Check it
column host format a24
column principal format a14
column privilege format a10
select host, lower_port, upper_port, principal, privilege
  from dba_host_aces
 where principal like 'APEX%';
select apex_instance_admin.get_parameter('IMAGE_PREFIX') as image_prefix from dual;
exit
