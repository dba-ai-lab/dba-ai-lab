-- New to DB? level-3: the SQL from the blog post, in order.

CREATE ROLE ai_reader LOGIN PASSWORD :'reader_pw';
GRANT CONNECT ON DATABASE library TO ai_reader;
GRANT USAGE ON SCHEMA public TO ai_reader;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO ai_reader;

SET ROLE ai_reader;
DELETE FROM loans WHERE loan_id = 1;
RESET ROLE;

EXPLAIN SELECT * FROM loans WHERE member_id = 3;

CREATE INDEX loans_member_id_idx ON loans(member_id);
ANALYZE loans;
EXPLAIN SELECT * FROM loans WHERE member_id = 3;
