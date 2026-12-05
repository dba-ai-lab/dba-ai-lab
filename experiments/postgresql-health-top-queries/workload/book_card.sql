-- Book detail card in the catalogue app.
\set b random(1, 20000)
SELECT title, author, genre, copies FROM library.books WHERE book_id = :b;
