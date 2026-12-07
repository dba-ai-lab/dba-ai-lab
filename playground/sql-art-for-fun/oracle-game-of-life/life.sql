-- Conway's Game of Life, 150 generations, in ONE Oracle query.
-- 23ai: VALUES in FROM. The engine: the MODEL clause (spreadsheet rules inside SQL).
WITH seed (y, line) AS (
  SELECT * FROM (VALUES
    ( 2, '........................O.....................................'),
    ( 3, '......................O.O........................OOO...OOO....'),
    ( 4, '............OO......OO............OO..........................'),
    ( 5, '...........O...O....OO............OO...........O....O.O....O..'),
    ( 6, 'OO........O.....O...OO.........................O....O.O....O..'),
    ( 7, 'OO........O...O.OO....O.O......................O....O.O....O..'),
    ( 8, '..........O.....O.......O........................OOO...OOO....'),
    ( 9, '...........O...O..............................................'),
    (10, '............OO...................................OOO...OOO....'),
    (11, '...............................................O....O.O....O..'),
    (12, '...............................................O....O.O....O..'),
    (13, '...............................................O....O.O....O..'),
    (15, '.................................................OOO...OOO....')
  ) v (y, line)
),
grid AS (
  SELECT x.n AS x, y.n AS y,
         CASE WHEN SUBSTR(s.line, x.n, 1) = 'O' THEN 1 ELSE 0 END AS alive
  FROM      (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 64) x
  CROSS JOIN (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 36) y
  LEFT JOIN seed s ON s.y = y.n
)
SELECT g, y, LISTAGG(CASE alive WHEN 1 THEN '#' ELSE '.' END) WITHIN GROUP (ORDER BY x) AS cells
FROM (
  SELECT * FROM (SELECT 0 AS g, x, y, alive FROM grid)
  MODEL
    DIMENSION BY (g, x, y)
    MEASURES (alive)
    RULES UPSERT ALL ITERATE (150) (
      alive[ITERATION_NUMBER + 1, ANY, ANY] =
        CASE NVL(alive[ITERATION_NUMBER, CV(x) - 1, CV(y) - 1], 0)
           + NVL(alive[ITERATION_NUMBER, CV(x),     CV(y) - 1], 0)
           + NVL(alive[ITERATION_NUMBER, CV(x) + 1, CV(y) - 1], 0)
           + NVL(alive[ITERATION_NUMBER, CV(x) - 1, CV(y)    ], 0)
           + NVL(alive[ITERATION_NUMBER, CV(x) + 1, CV(y)    ], 0)
           + NVL(alive[ITERATION_NUMBER, CV(x) - 1, CV(y) + 1], 0)
           + NVL(alive[ITERATION_NUMBER, CV(x),     CV(y) + 1], 0)
           + NVL(alive[ITERATION_NUMBER, CV(x) + 1, CV(y) + 1], 0)
          WHEN 3 THEN 1
          WHEN 2 THEN alive[ITERATION_NUMBER, CV(x), CV(y)]
          ELSE 0
        END
    )
)
GROUP BY g, y
ORDER BY g, y;
