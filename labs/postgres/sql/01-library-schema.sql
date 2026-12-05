-- PostgreSQL AI Lab - sample "city library" database for AI / MCP tests.
-- Runs once, on the first start of an empty data volume (docker-entrypoint-initdb.d).
\connect labdb

CREATE EXTENSION IF NOT EXISTS pg_stat_statements;
CREATE EXTENSION IF NOT EXISTS vector;
CREATE EXTENSION IF NOT EXISTS hypopg;

CREATE SCHEMA library;
SET search_path = library, public;

CREATE TABLE branches (
    branch_id   smallint PRIMARY KEY,
    name        text NOT NULL,
    district    text NOT NULL,
    opened_on   date NOT NULL
);

CREATE TABLE books (
    book_id     integer PRIMARY KEY,
    title       text NOT NULL,
    author      text NOT NULL,
    genre       text NOT NULL,
    published   smallint NOT NULL,
    branch_id   smallint NOT NULL REFERENCES branches,
    copies      smallint NOT NULL DEFAULT 1
);

CREATE TABLE members (
    member_id   integer PRIMARY KEY,
    full_name   text NOT NULL,
    joined_on   date NOT NULL,
    home_branch smallint NOT NULL REFERENCES branches,
    tier        text NOT NULL CHECK (tier IN ('basic', 'student', 'premium'))
);

-- No index on member_id or due_on on purpose: a tuning exercise for the AI.
CREATE TABLE loans (
    loan_id     bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    book_id     integer NOT NULL REFERENCES books,
    member_id   integer NOT NULL REFERENCES members,
    loaned_on   date NOT NULL,
    due_on      date NOT NULL,
    returned_on date
);

INSERT INTO branches VALUES
 (1, 'Central Library',   'Old Town',   '1962-04-02'),
 (2, 'Riverside Branch',  'Riverside',  '1988-09-15'),
 (3, 'Hilltop Branch',    'Hilltop',    '1995-03-01'),
 (4, 'Harbour Reading Room', 'Harbour', '2004-06-21'),
 (5, 'Tech Park Branch',  'North Park', '2019-01-10');

INSERT INTO books
SELECT g,
       initcap((ARRAY['silent','broken','golden','hidden','last','winter','paper','iron','glass','quiet'])[1 + g % 10])
         || ' ' || initcap((ARRAY['river','garden','engine','harbour','index','lantern','orchard','signal','tower','archive'])[1 + (g / 10) % 10])
         || ' ' || g,
       (ARRAY['A. Novak','M. Ortega','L. Chen','S. Okafor','R. Lindqvist','D. Kaya','P. Rossi','J. Mbeki'])[1 + g % 8],
       (ARRAY['fiction','history','science','children','crime','poetry','technology','travel'])[1 + (g * 7) % 8],
       1950 + (g * 13) % 75,
       1 + g % 5,
       1 + g % 4
FROM generate_series(1, 20000) g;

INSERT INTO members
SELECT g,
       -- names from five cultures (Turkish, American, French, Spanish, Chinese), evenly spread
       (ARRAY[['Ayşe','Mehmet','Elif','Emre','Zeynep','Burak','Selin','Kaan'],
              ['Emily','James','Olivia','Michael','Sophia','Daniel','Ava','Ryan'],
              ['Camille','Lucas','Chloé','Hugo','Léa','Julien','Manon','Antoine'],
              ['Lucía','Javier','Carmen','Diego','Sofía','Pablo','Elena','Álvaro'],
              ['Wei','Li Na','Jun','Mei','Hao','Xiu','Chen Yu','Lan']])[1 + abs(hashint4(g)) % 5][1 + abs(hashint4(g + 8000)) % 8] || ' '
         || (ARRAY[['Yılmaz','Kaya','Demir','Şahin','Çelik','Aydın','Öztürk','Arslan'],
                   ['Smith','Johnson','Brown','Miller','Davis','Wilson','Taylor','Moore'],
                   ['Martin','Bernard','Dubois','Lefèvre','Moreau','Laurent','Girard','Fontaine'],
                   ['García','Fernández','López','Martínez','Sánchez','Romero','Navarro','Torres'],
                   ['Wang','Li','Zhang','Liu','Chen','Yang','Zhao','Huang']])[1 + abs(hashint4(g)) % 5][1 + abs(hashint4(g + 16000)) % 8],
       date '2015-01-01' + (g * 37) % 3900,
       1 + (g * 3) % 5,
       (ARRAY['basic','basic','basic','student','premium'])[1 + g % 5]
FROM generate_series(1, 8000) g;

-- ~400k loans over the last ~5 years; recent loans are often still out (some overdue).
INSERT INTO loans (book_id, member_id, loaned_on, due_on, returned_on)
SELECT (1 + (g * 7919) % 20000)::int,
       (1 + (g * 104729) % 8000)::int,
       d,
       d + 21,
       CASE WHEN d > current_date - 60 AND g % 3 = 0 THEN NULL
            ELSE d + (g % 30)::int END
FROM (SELECT g, current_date - (g % 1800)::int AS d FROM generate_series(1::bigint, 400000) g) s;

ANALYZE;
