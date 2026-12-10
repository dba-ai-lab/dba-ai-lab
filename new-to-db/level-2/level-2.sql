-- New to DB? level-2: the SQL from the blog post, in order.

SELECT title, author, genre FROM books ORDER BY title;

SELECT m.full_name, b.title, l.due_on,
       DATE '2026-12-10' - l.due_on AS days_late
FROM loans l
JOIN members m USING (member_id)
JOIN books b   USING (book_id)
WHERE l.returned_on IS NULL
  AND l.due_on < DATE '2026-12-10'
ORDER BY days_late DESC;

SELECT b.genre, count(*) AS loans
FROM loans l JOIN books b USING (book_id)
GROUP BY b.genre
ORDER BY loans DESC;

SELECT * FROM loans WHERE returned_on IS NOT NULL;
