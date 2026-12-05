-- Manager dashboard: most borrowed genres per branch in the last 90 days (heavy, runs rarely).
SELECT br.name AS branch, b.genre, count(*) AS loans
FROM library.loans l
JOIN library.books b ON b.book_id = l.book_id
JOIN library.branches br ON br.branch_id = b.branch_id
WHERE l.loaned_on >= current_date - 90
GROUP BY br.name, b.genre
ORDER BY loans DESC
LIMIT 10;
