-- A maze that builds and solves itself, in ONE Oracle query (port of the PostgreSQL version).
-- 40 x 22 cells, cell number k = y * 40 + x.
-- Without a CYCLE clause Oracle stops this with ORA-32044. It compares a new row with its ancestors on the
-- columns the recursive WHERE uses, here only "stack", and after a step back the stack is a value seen before.
WITH dirs (d, dx, dy) AS (SELECT * FROM (VALUES (0, 0, -1), (1, 1, 0), (2, 0, 1), (3, -1, 0)) v (d, dx, dy)),
carve (step, cur, prev, stack, seen) AS (
  SELECT 0, 0, -1, CAST('|000|' AS varchar2(4000)), CAST('1' || RPAD('0', 879, '0') AS varchar2(880))
  FROM dual
  UNION ALL
  SELECT c.step + 1,
         COALESCE(m.nk, TO_NUMBER(SUBSTR(c.stack, 6, 3))),
         CASE WHEN m.nk IS NULL THEN -1 ELSE c.cur END,
         CASE WHEN m.nk IS NULL THEN SUBSTR(c.stack, 5) ELSE '|' || LPAD(m.nk, 3, '0') || c.stack END,
         CASE WHEN m.nk IS NULL THEN c.seen ELSE SUBSTR(c.seen, 1, m.nk) || '1' || SUBSTR(c.seen, m.nk + 2) END
  FROM carve c
  OUTER APPLY (                              -- a random unvisited neighbour, or nothing (then step back)
    SELECT n.y * 40 + n.x AS nk
    FROM (SELECT d, MOD(c.cur, 40) + dx AS x, TRUNC(c.cur / 40) + dy AS y,
                 MOD(MOD(c.step * 7919 + c.cur * 104729, 10007) * 4 + d, 10007) AS h   -- pseudo-random
          FROM dirs) n
    WHERE n.x BETWEEN 0 AND 39 AND n.y BETWEEN 0 AND 21
      AND SUBSTR(c.seen, n.y * 40 + n.x + 1, 1) = '0'
    ORDER BY MOD(n.h * n.h, 10007), n.d
    FETCH FIRST 1 ROW ONLY
  ) m
  WHERE c.stack <> '|'
) CYCLE step SET loop_flag TO 'Y' DEFAULT 'N',   -- without it: ORA-32044 (see note at the top)
edges (a, b) AS (
  SELECT prev, cur FROM carve WHERE prev >= 0
  UNION ALL
  SELECT cur, prev FROM carve WHERE prev >= 0
),
solve (k, parent, path) AS (
  SELECT 0, -1, CAST('|000|' AS varchar2(4000)) FROM dual
  UNION ALL
  SELECT e.b, s.k, s.path || LPAD(e.b, 3, '0') || '|'
  FROM solve s JOIN edges e ON e.a = s.k AND e.b <> s.parent
),
route (path) AS (SELECT path FROM solve WHERE k = 879),
grid (r, c, k1, k2) AS (                     -- 45 x 81 characters: walls, cells and the gaps between them
  SELECT r, c,
         CASE WHEN r = 1 AND c = 0 THEN 0 WHEN r = 43 AND c = 80 THEN 879
              WHEN MOD(r, 2) = 1 AND MOD(c, 2) = 1 THEN TRUNC(r / 2) * 40 + TRUNC(c / 2)
              WHEN MOD(r, 2) = 1 AND MOD(c, 2) = 0 AND c BETWEEN 2 AND 78 THEN TRUNC(r / 2) * 40 + c / 2 - 1
              WHEN MOD(r, 2) = 0 AND MOD(c, 2) = 1 AND r BETWEEN 2 AND 42 THEN (r / 2 - 1) * 40 + TRUNC(c / 2) END,
         CASE WHEN r = 1 AND c = 0 THEN 0 WHEN r = 43 AND c = 80 THEN 879
              WHEN MOD(r, 2) = 1 AND MOD(c, 2) = 1 THEN TRUNC(r / 2) * 40 + TRUNC(c / 2)
              WHEN MOD(r, 2) = 1 AND MOD(c, 2) = 0 AND c BETWEEN 2 AND 78 THEN TRUNC(r / 2) * 40 + c / 2
              WHEN MOD(r, 2) = 0 AND MOD(c, 2) = 1 AND r BETWEEN 2 AND 42 THEN r / 2 * 40 + TRUNC(c / 2) END
  FROM (SELECT LEVEL - 1 AS r FROM dual CONNECT BY LEVEL <= 45)
  CROSS JOIN (SELECT LEVEL - 1 AS c FROM dual CONNECT BY LEVEL <= 81)
)
SELECT LISTAGG(
         CASE WHEN g.k1 IS NULL THEN '##'
              WHEN g.k1 <> g.k2 AND NOT EXISTS (SELECT 1 FROM edges e WHERE e.a = g.k1 AND e.b = g.k2) THEN '##'
              WHEN INSTR(t.path, '|' || LPAD(g.k1, 3, '0') || '|') > 0
               AND INSTR(t.path, '|' || LPAD(g.k2, 3, '0') || '|') > 0 THEN '()'
              ELSE '  ' END) WITHIN GROUP (ORDER BY g.c) AS maze
FROM grid g CROSS JOIN route t
GROUP BY g.r
ORDER BY g.r;
