CREATE EXTENSION IF NOT EXISTS vector;
CREATE TABLE runbooks (id integer PRIMARY KEY, title text NOT NULL, embedding vector(3) NOT NULL);
INSERT INTO runbooks VALUES
  (201, 'Delayed dashboard refresh', '[4,0,0]'),
  (202, 'Resetting a password', '[0,1,0]'),
  (203, 'Delivery status notifications', '[3,4,0]');
CREATE SCHEMA support;
CREATE TABLE support.tickets (id integer PRIMARY KEY, queue text NOT NULL, status text NOT NULL);
INSERT INTO support.tickets
SELECT n, CASE WHEN n <= 8 THEN 'Billing' WHEN n <= 13 THEN 'Access' ELSE 'Delivery' END,
       CASE WHEN n IN (7,8,12,13,16,17) THEN 'closed' ELSE 'open' END
FROM generate_series(1,17) AS n;
CREATE ROLE support_reader LOGIN;
ALTER ROLE support_reader PASSWORD :'reader_password';
GRANT CONNECT ON DATABASE support_lab TO support_reader;
GRANT USAGE ON SCHEMA support TO support_reader;
GRANT SELECT ON support.tickets TO support_reader;
ALTER ROLE support_reader SET statement_timeout = '3s';