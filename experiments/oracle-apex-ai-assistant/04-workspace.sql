-- 04-workspace.sql: an APEX workspace on the WATERLAB schema, with one developer
-- Run as SYS. The developer password is asked for (hidden) and never stored:
--   docker cp . oracle-free:/tmp/apexai   (once, from this folder)
--   docker exec -it oracle-free sqlplus / as sysdba @/tmp/apexai/04-workspace.sql
-- Same as Administration Services > Manage Workspaces > Create Workspace in the browser.
set verify off feedback off serveroutput on
whenever sqlerror exit failure
accept labdev_pw char prompt 'Password for the APEX developer LABDEV: ' hide
alter session set container = FREEPDB1;

begin
  apex_instance_admin.add_workspace(
    p_workspace      => 'WATERLAB',
    p_primary_schema => 'WATERLAB');
  commit;

  apex_util.set_workspace('WATERLAB');
  apex_util.create_user(
    p_user_name                    => 'LABDEV',
    p_web_password                 => '&labdev_pw',
    p_developer_privs              => 'ADMIN:CREATE:DATA_LOADER:EDIT:HELP:MONITOR:SQL',
    p_change_password_on_first_use => 'N');
  commit;

  -- AI budget for this workspace: 200,000 tokens per 24 hours (Manage Workspaces > AI Services in the browser)
  apex_instance_admin.set_workspace_parameter(
    p_workspace => 'WATERLAB',
    p_parameter => 'AI_MAX_TOKENS',
    p_value     => '200000');
  commit;
end;
/
column workspace format a12
select workspace, ai_is_enabled_yn, ai_max_tokens from apex_workspaces where workspace = 'WATERLAB';
exit
