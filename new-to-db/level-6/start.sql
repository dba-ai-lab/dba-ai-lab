-- New to DB? level-6: start state. Run this first if you start here, or to try the level again.
-- It only touches the lab database.

-- Back to the starting library: 4 members, 5 books, 6 loans, no extra indexes.
DROP TABLE IF EXISTS loans, books, members;

CREATE TABLE members (
  member_id   integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  full_name   text NOT NULL,
  joined_on   date NOT NULL DEFAULT current_date
);

CREATE TABLE books (
  book_id     integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  title       text NOT NULL,
  author      text NOT NULL,
  genre       text NOT NULL
);

CREATE TABLE loans (
  loan_id     integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  member_id   integer NOT NULL REFERENCES members(member_id),
  book_id     integer NOT NULL REFERENCES books(book_id),
  loaned_on   date NOT NULL,
  due_on      date NOT NULL,
  returned_on date
);

INSERT INTO members (full_name, joined_on) VALUES
  ('Ada Brook',   '2025-01-12'),
  ('Ben Ortiz',   '2025-03-02'),
  ('Cleo Varga',  '2025-06-20'),
  ('Dev Malik',   '2026-02-14');

INSERT INTO books (title, author, genre) VALUES
  ('The Quiet Index',     'M. Hale',    'Mystery'),
  ('Rows and Columns',    'T. Iqbal',   'Non-fiction'),
  ('Night Shift Server',  'R. Collins', 'Thriller'),
  ('A Garden of Keys',    'L. Moreau',  'Fantasy'),
  ('Backups at Dawn',     'S. Novak',   'Thriller');

INSERT INTO loans (member_id, book_id, loaned_on, due_on, returned_on) VALUES
  (1, 1, '2026-11-01', '2026-11-15', '2026-11-14'),
  (1, 3, '2026-11-20', '2026-12-04', NULL),
  (2, 2, '2026-11-25', '2026-12-09', NULL),
  (3, 5, '2026-12-01', '2026-12-15', NULL),
  (3, 4, '2026-10-10', '2026-10-24', '2026-10-30'),
  (4, 3, '2026-09-01', '2026-09-15', '2026-09-12');

-- The level 4 data: 50,000 more members, 200,000 more loans, and the index.
INSERT INTO members (full_name, joined_on)
SELECT 'Member ' || g, DATE '2025-01-01' + (g % 600)
FROM generate_series(1, 50000) g;

INSERT INTO loans (member_id, book_id, loaned_on, due_on, returned_on)
SELECT 1 + (g * 7919) % 50004, 1 + g % 5,
       DATE '2026-01-01' + g % 340, DATE '2026-01-15' + g % 340, DATE '2026-01-10' + g % 340
FROM generate_series(1, 200000) g;

CREATE INDEX loans_member_id_idx ON loans(member_id);
ANALYZE;
