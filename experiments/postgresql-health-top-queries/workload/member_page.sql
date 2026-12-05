-- Member account page: books this member still has at home.
\set m random(1, 8000)
SELECT l.loan_id, b.title, l.due_on
FROM library.loans l
JOIN library.books b ON b.book_id = l.book_id
WHERE l.member_id = :m
  AND l.returned_on IS NULL
ORDER BY l.due_on;
