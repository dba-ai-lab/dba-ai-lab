-- New to DB? level-4: the SQL from the blog post, in order.

DROP INDEX IF EXISTS loans_member_id_idx;

INSERT INTO members (full_name, joined_on)
SELECT 'Member ' || g, DATE '2025-01-01' + (g % 600)
FROM generate_series(1, 50000) g;

INSERT INTO loans (member_id, book_id, loaned_on, due_on, returned_on)
SELECT 1 + (g * 7919) % 50004, 1 + g % 5,
       DATE '2026-01-01' + g % 340, DATE '2026-01-15' + g % 340, DATE '2026-01-10' + g % 340
FROM generate_series(1, 200000) g;

ANALYZE;

EXPLAIN ANALYZE SELECT * FROM loans WHERE member_id = 4242;

CREATE INDEX loans_member_id_idx ON loans(member_id);
EXPLAIN ANALYZE SELECT * FROM loans WHERE member_id = 4242;
