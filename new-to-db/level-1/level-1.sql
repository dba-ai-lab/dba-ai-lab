-- New to DB? level-1: the SQL from the blog post, in order.

INSERT INTO loans (member_id, book_id, loaned_on, due_on)
VALUES (99, 1, DATE '2026-12-10', DATE '2026-12-24');

BEGIN;
DELETE FROM loans WHERE returned_on IS NOT NULL;
SELECT count(*) FROM loans;   -- 3
ROLLBACK;
SELECT count(*) FROM loans;   -- 6 again
