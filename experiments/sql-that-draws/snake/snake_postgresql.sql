-- Snake that plays itself, in ONE PostgreSQL query.
-- Board 24 x 16. The snake is a string of cells: '|xxyy|xxyy|...|', head first.
WITH RECURSIVE
dirs (d, dx, dy) AS (VALUES (0, 0, -1), (1, 1, 0), (2, 0, 1), (3, -1, 0)),
cells (k) AS (SELECT generate_series(0, 383)),
game (step, hx, hy, body, ax, ay, score) AS (
  SELECT 0, 4, 8, '|0408|0308|0208|'::text, 17, 0, 0
  UNION ALL
  SELECT g.step + 1, m.nx, m.ny,
         '|' || m.code || CASE WHEN m.eat THEN g.body ELSE left(g.body, -5) END,
         CASE WHEN m.eat THEN a.x ELSE g.ax END,
         CASE WHEN m.eat THEN a.y ELSE g.ay END,
         g.score + m.eat::int
  FROM game g
  CROSS JOIN LATERAL (                       -- pick the move: safe, not a dead end, closest to the apple
    SELECT n.nx, n.ny, n.code, (n.nx = g.ax AND n.ny = g.ay) AS eat
    FROM (SELECT d, g.hx + dx AS nx, g.hy + dy AS ny,
                 lpad((g.hx + dx)::text, 2, '0') || lpad((g.hy + dy)::text, 2, '0') AS code
          FROM dirs) n
    WHERE n.nx BETWEEN 0 AND 23 AND n.ny BETWEEN 0 AND 15
      AND position('|' || n.code || '|' IN left(g.body, -5)) = 0
    ORDER BY CASE WHEN (SELECT count(*) FROM dirs e
                        WHERE n.nx + e.dx BETWEEN 0 AND 23 AND n.ny + e.dy BETWEEN 0 AND 15
                          AND position('|' || lpad((n.nx + e.dx)::text, 2, '0') || lpad((n.ny + e.dy)::text, 2, '0') || '|'
                                       IN '|' || n.code || left(g.body, -5)) = 0) = 0
                  THEN 1000 ELSE 0 END
             + abs(n.nx - g.ax) + abs(n.ny - g.ay), n.d
    LIMIT 1
  ) m
  CROSS JOIN LATERAL (                       -- next apple: first free cell after a pseudo-random start
    SELECT c.k % 24 AS x, c.k / 24 AS y
    FROM cells c
    WHERE position('|' || lpad((c.k % 24)::text, 2, '0') || lpad((c.k / 24)::text, 2, '0') || '|'
                   IN '|' || m.code || g.body) = 0
    ORDER BY (c.k - ((g.score + 1) * 131 + 17) % 384 + 384) % 384
    LIMIT 1
  ) a
  WHERE g.step < 3000
)
SELECT step, score, ax, ay, body FROM game ORDER BY step;
