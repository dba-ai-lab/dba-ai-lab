-- 01_lab_user_setup.sql
-- Runs ONCE, when the database is first created (gvenzl/oracle-free runs
-- every *.sql in /container-entrypoint-initdb.d with SQL*Plus as SYS,
-- connected to the root container CDB$ROOT - hence the ALTER SESSION below).
--
-- The image has already created the APP_USER (default LAB) in FREEPDB1 with
-- DB_DEVELOPER_ROLE and unlimited quota on USERS. This script adds what the
-- vector / Ollama lab needs on top of that.

WHENEVER SQLERROR EXIT SQL.SQLCODE
SET VERIFY OFF
SET SERVEROUTPUT ON

ALTER SESSION SET CONTAINER = FREEPDB1;

-- Pick up the user name from the container's APP_USER environment variable
-- (SQL*Plus cannot read it directly; SYS can, via DBMS_SYSTEM.GET_ENV).
-- Falls back to LAB if the variable is not set.
COLUMN app_user NEW_VALUE app_user NOPRINT
VARIABLE app_user VARCHAR2(128)
BEGIN
  SYS.DBMS_SYSTEM.GET_ENV('APP_USER', :app_user);
  :app_user := UPPER(NVL(TRIM(:app_user), 'LAB'));
END;
/
SELECT :app_user AS app_user FROM dual;
PROMPT Configuring lab user &app_user in FREEPDB1 ...

-- Already granted by the image; repeated so this script is self-explanatory.
GRANT DB_DEVELOPER_ROLE TO &app_user;
ALTER USER &app_user QUOTA UNLIMITED ON users;

-- Needed to load ONNX embedding models into the database
-- (DBMS_VECTOR.LOAD_ONNX_MODEL) - optional part of the lab.
GRANT CREATE MINING MODEL TO &app_user;

-- Network ACL: allow the lab user to call Ollama on the Windows host
-- (http://host.docker.internal:11434) through DBMS_VECTOR / UTL_HTTP.
-- Only this host and port are opened.
BEGIN
  DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE(
    host       => 'host.docker.internal',
    lower_port => 11434,
    upper_port => 11434,
    ace        => xs$ace_type(
                    privilege_list => xs$name_list('connect'),
                    principal_name => '&app_user',
                    principal_type => xs_acl.ptype_db));
  -- Name resolution privilege (no port range allowed for "resolve").
  DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE(
    host       => 'host.docker.internal',
    ace        => xs$ace_type(
                    privilege_list => xs$name_list('resolve'),
                    principal_name => '&app_user',
                    principal_type => xs_acl.ptype_db));
  COMMIT;
END;
/

PROMPT Lab user &app_user configured.
