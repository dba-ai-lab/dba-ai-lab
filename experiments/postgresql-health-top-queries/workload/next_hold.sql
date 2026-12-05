-- Returns desk: who is next in the queue for this book?
\set b random(1, 20000)
SELECT hold_id, member_id, placed_at
FROM library.holds
WHERE book_id = :b AND status = 'waiting'
ORDER BY placed_at
LIMIT 1;
