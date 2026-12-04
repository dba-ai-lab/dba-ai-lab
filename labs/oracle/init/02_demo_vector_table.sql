-- 02_demo_vector_table.sql
-- Runs ONCE at first database creation, as SYS in CDB$ROOT (see 01_...).
-- Creates two small tables in the lab user's schema in FREEPDB1:
--   VECTOR_DEMO  3-dimensional toy vectors, with rows, for first experiments
--   DOCS         empty table sized for Ollama "nomic-embed-text" (768 dims)

WHENEVER SQLERROR EXIT SQL.SQLCODE
SET VERIFY OFF

ALTER SESSION SET CONTAINER = FREEPDB1;

COLUMN app_user NEW_VALUE app_user NOPRINT
VARIABLE app_user VARCHAR2(128)
BEGIN
  SYS.DBMS_SYSTEM.GET_ENV('APP_USER', :app_user);
  :app_user := UPPER(NVL(TRIM(:app_user), 'LAB'));
END;
/
SELECT :app_user AS app_user FROM dual;

CREATE TABLE &app_user..vector_demo (
  id        NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  label     VARCHAR2(50) NOT NULL,
  embedding VECTOR(3, FLOAT32)
);

INSERT INTO &app_user..vector_demo (label, embedding) VALUES
  ('apple',  '[0.9, 0.1, 0.0]'),
  ('banana', '[0.8, 0.3, 0.0]'),
  ('car',    '[0.0, 0.2, 0.9]'),
  ('truck',  '[0.1, 0.1, 1.0]');

CREATE TABLE &app_user..docs (
  id        NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  title     VARCHAR2(200),
  content   CLOB,
  embedding VECTOR(768, FLOAT32)   -- nomic-embed-text returns 768 dimensions
);

COMMIT;

PROMPT Demo tables VECTOR_DEMO and DOCS created for &app_user..
