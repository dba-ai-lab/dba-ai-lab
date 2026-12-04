-- smoke-test.sql
-- Run from VS Code (Oracle SQL Developer extension, "Run Script" / F5)
-- connected to localhost:1521/FREEPDB1 as LAB or as SYSTEM.
-- Every statement in sections 1-3 must return rows without an ORA- error.

-- ---------------------------------------------------------------------------
-- 1. Version banner (expect: Oracle ... Free, version 23.26.x)
-- ---------------------------------------------------------------------------
SELECT banner_full FROM v$version;

-- ---------------------------------------------------------------------------
-- 2. Where am I? (expect: CON_NAME = FREEPDB1, not CDB$ROOT)
-- ---------------------------------------------------------------------------
SELECT sys_context('USERENV', 'CON_NAME')     AS con_name,
       sys_context('USERENV', 'SESSION_USER') AS session_user,
       sys_context('USERENV', 'SERVICE_NAME') AS service_name
FROM   dual;

-- ---------------------------------------------------------------------------
-- 3. AI Vector Search: VECTOR column, insert, similarity query
--    (TABLESPACE users is explicit so this also works as SYSTEM, whose
--     default tablespace cannot hold VECTOR columns.)
-- ---------------------------------------------------------------------------
CREATE TABLE smoke_vec (
  id    NUMBER PRIMARY KEY,
  label VARCHAR2(20),
  v     VECTOR(3, FLOAT32)
) TABLESPACE users;

INSERT INTO smoke_vec VALUES (1, 'x-axis',      '[1, 0, 0]');
INSERT INTO smoke_vec VALUES (2, 'y-axis',      '[0, 1, 0]');
INSERT INTO smoke_vec VALUES (3, 'almost-x',    '[0.9, 0.1, 0]');
INSERT INTO smoke_vec VALUES (4, 'opposite-x',  '[-1, 0, 0]');
COMMIT;

-- Expect the order: x-axis (0), almost-x (~0.006), y-axis (1), opposite-x (2)
SELECT id,
       label,
       ROUND(VECTOR_DISTANCE(v, TO_VECTOR('[1, 0, 0]'), COSINE), 4) AS cosine_distance
FROM   smoke_vec
ORDER  BY VECTOR_DISTANCE(v, TO_VECTOR('[1, 0, 0]'), COSINE)
FETCH  FIRST 4 ROWS ONLY;

DROP TABLE smoke_vec PURGE;

-- ===========================================================================
-- 4. OPTIONAL - embeddings from Ollama on the Windows host
-- ===========================================================================
-- Run this section as LAB (the network ACL created at install time is for
-- the lab user only; as SYSTEM you get ORA-20002 / ORA-29273 "HTTP request
-- failed").
--
-- Prerequisites on Windows:
--   * Ollama is running and listens on all interfaces
--     (environment variable OLLAMA_HOST=0.0.0.0, then restart Ollama)
--   * the model is present:  ollama pull nomic-embed-text
--   * Windows Firewall allows inbound TCP 11434 from the WSL/Docker network
--
-- Expect: DIMS = 768 and the first numbers of the vector.
-- The first call can take a while (Ollama loads the model into memory).
-- ORA-29273 / ORA-12541 / timeout as LAB = the database cannot reach Ollama
-- (check the three prerequisites above).
-- ===========================================================================
SELECT VECTOR_DIMENSION_COUNT(e)                 AS dims,
       DBMS_LOB.SUBSTR(VECTOR_SERIALIZE(e RETURNING CLOB), 60, 1) AS first_values
FROM  (SELECT DBMS_VECTOR.UTL_TO_EMBEDDING(
                'Oracle Database can store and search vectors.',
                JSON('{
                  "provider": "ollama",
                  "host"    : "local",
                  "url"     : "http://host.docker.internal:11434/api/embeddings",
                  "model"   : "nomic-embed-text"
                }')) AS e
       FROM dual);
