# SQL Art for Fun

Five small things I built just for fun: plain SQL queries that draw a picture, run a simulation or play a game.
No Python, no PL/SQL loop, no graphics library. Each one is a single `SELECT`.

They only read. Nothing creates a table or writes a row, so you can paste them into any lab database.

Blog page: [SQL Art for Fun](https://www.dba-ai-lab.com/p/sql-art-for-fun.html) · Snake write-up: [I Made SQL Play Snake](https://www.dba-ai-lab.com/2026/12/i-made-sql-play-snake-postgresql-sql.html) · Maze write-up: [One SQL Query Digs a Maze and Solves It](https://www.dba-ai-lab.com/2026/12/one-sql-query-digs-maze-and-solves-it.html)

| Folder | Database | What it does |
|---|---|---|
| [sqlserver-mandala](sqlserver-mandala) | SQL Server 2022 | Draws a mandala with the `geometry` type. 83 rows = 83 shapes |
| [oracle-game-of-life](oracle-game-of-life) | Oracle 23ai / 26ai | Conway's Game of Life, 150 generations, using the `MODEL` clause |
| [postgresql-mandelbrot-duel](postgresql-mandelbrot-duel) | PostgreSQL 17 | Two AI models get the same prompt: draw the Mandelbrot set in one query |
| [snake](snake) | PostgreSQL, SQL Server, Oracle | A Snake game that plays itself. The same game in all three engines |
| [maze](maze) | PostgreSQL, SQL Server, Oracle | Digs a maze, then finds the way out. The same maze in all three engines |

My lab: Docker on a 16 GB Windows laptop. PostgreSQL 17.12, SQL Server 2022, Oracle AI Database 26ai Free 23.26.3.

## SQL Server: a mandala from one SELECT

![SQL Server mandala](images/sqlserver-mandala.png)

How to run it:

1. Open `sqlserver-mandala/mandala.sql` in SSMS and press F5.
2. Click the **Spatial results** tab next to Results and Messages.

How it works: every petal is an ellipse. `COS` and `SIN` work out 61 points on it, and `STRING_AGG` turns them into
`'POLYGON((x y, x y, ...))'`. `geometry::STGeomFromText` turns that text into a shape. The two rings are a big
`STBuffer` circle with a smaller one taken out by `STDifference`. Change the numbers in the `VALUES` list at the top
and you get a different pattern.

Things to know:

- `GENERATE_SERIES` needs SQL Server 2022 and database compatibility level 160. On older versions, swap that line for
  a numbers CTE, for example
  `CROSS APPLY (SELECT TOP (r.petals) ROW_NUMBER() OVER (ORDER BY (SELECT 1)) - 1 AS value FROM sys.all_objects) k`.
- SSMS picks its own colours, one per row. My image is drawn from the same query output, but in the blog colours.

## Oracle: Game of Life in the MODEL clause

![Oracle Game of Life](images/oracle-game-of-life.png)

The start board has a Gosper glider gun (it keeps shooting gliders) and a pulsar. `MODEL ... RULES UPSERT ALL
ITERATE (150)` treats the board like a spreadsheet: each cell of the next generation looks at its 8 neighbours.
The start board uses `VALUES` in the `FROM` clause, which is new in 23ai.

```sql
SET PAGESIZE 0 LINESIZE 200 TIMING ON
@life.sql
```

Result in my lab: 151 boards (generation 0 to 150), 5,436 rows, 20.3 s. I checked all 150 steps against a plain
Python Game of Life, cell by cell. No differences.

## PostgreSQL: Mandelbrot, Claude Opus 5.5 vs GPT-6.2 Astra

![Mandelbrot duel](images/mandelbrot-duel.png)

Both models got the same prompt (`prompt.txt`) and no database access. GPT-6.2 Astra ran through the Codex CLI,
read-only. Claude Opus 5.5 ran as a sub-agent with no tools. I saved their answers as they came back and ran them myself.

| | GPT-6.2 Astra | Claude Opus 5.5 |
|---|---|---|
| Followed the rules (40 rows x 100 characters, plain SQL, recursive CTE) | yes, first try | yes, first try |
| Median run time (5 runs, psql `\timing`) | 0.12 s | 0.51 s |
| Rows the recursive CTE produced | 106,610 | 252,658 |
| Max iterations per point | 96 | 300 |

The speed gap comes mostly from the iteration count: Claude went deeper, GPT stopped earlier.
That's one prompt and one run per model, so take it as a fun result, not a benchmark.

```bash
psql -At -c "\timing on" -f gpt-6.2-astra.sql
psql -At -c "\timing on" -f claude-opus-5.5.sql
```

## Snake: the same game in three databases

![Snake gameplay](images/snake-gameplay.png)

A 24 x 16 board. One recursive CTE plays the whole game. On every move it picks a safe cell, avoids dead ends
and heads for the apple. When the snake eats, the query places the next apple on the first free cell after a
pseudo-random start. The snake is a plain string of cells: `'|xxyy|xxyy|...|'`, head first.

Result: score 71, 1,611 moves, then it traps itself and the recursion stops.

![Same snake, three databases](images/snake-three-engines.png)

The game is the same in all three engines, row for row (`snake/expected_output.txt`). What each engine needed:

| Engine | What happened | Median of 3 runs |
|---|---|---|
| PostgreSQL 17 | `CROSS JOIN LATERAL (... ORDER BY ... LIMIT 1)` picks the move. Ran as written | 0.85 s |
| SQL Server 2022 | `TOP` in the recursive part: Msg 461. `COUNT` in the recursive part: Msg 467. So the move comes from `ROW_NUMBER()` and the free-neighbour count from four `CASE` sums | 2.46 s |
| Oracle 26ai | The straight port stopped with ORA-32044 "cycle detected". Adding `CYCLE step SET is_cycle TO 'Y' DEFAULT 'N'` fixed it | 2.48 s |

Times are what each client reported: psql `\timing`, SQL Server `SET STATISTICS TIME` elapsed, SQL*Plus `TIMING`.

To compare the output yourself:

```bash
# PostgreSQL
psql -At -F'|' -f snake_postgresql.sql > pg.txt
# SQL Server
sqlcmd -C -S localhost -U sa -h -1 -s '|' -W -i snake_sqlserver.sql > ms.txt
# Oracle (SQL*Plus: SET PAGESIZE 0 LINESIZE 2100 FEEDBACK OFF HEADING OFF first)
sqlplus -s user@FREEPDB1 @snake_oracle.sql > ora.txt
```

Each line is `step|score|apple_x|apple_y|` followed by the snake's body.

## Maze: dig it, then solve it

The full story, including why Oracle saw a cycle: [the blog post](https://www.dba-ai-lab.com/2026/12/one-sql-query-digs-maze-and-solves-it.html).

![Solved maze](images/maze-solved.png)

40 x 22 cells. The query has two recursive CTEs:

- `carve` digs the maze with a depth-first "recursive backtracker". It walks to a random unvisited neighbour, and when
  there is none it steps back. The stack is a string (`'|kkk|kkk|...|'`, top first) and the visited cells are an
  880-character string of `0` and `1`. The random choice is just arithmetic on the step and cell number, so every engine
  digs the same maze.
- `solve` walks the finished maze from the top-left cell and keeps the path. The row for the bottom-right cell holds
  the way out.

The last `SELECT` draws it as 45 lines of text: `##` is a wall, `()` is the way out (385 cells of the 880).

![Same maze, three databases](images/maze-three-engines.png)

Same output in all three engines, byte for byte (`maze/expected_output.txt`):

| Engine | What happened | Median of 3 runs |
|---|---|---|
| PostgreSQL 17 | `LEFT JOIN LATERAL (... LIMIT 1) ON true` picks the neighbour or nothing. Ran as written | 0.19 s |
| SQL Server 2022 | `TOP` in the recursive part: Msg 461 again, so `ROW_NUMBER()` inside the `OUTER APPLY`. Then Msg 130: no subquery inside `STRING_AGG`, so the characters get their own CTE first | 3.35 s |
| Oracle 26ai | ORA-32044 "cycle detected", fixed with `CYCLE step SET loop_flag TO 'Y' DEFAULT 'N'` | 2.44 s |

Why Oracle saw a cycle: without a `CYCLE` clause it compares each new row with its ancestor rows, but only on the
columns used in the recursive member's `WHERE`. Here that's just `stack`, and after a step back the stack is a string
it has seen before. Adding `AND c.step < 100000` to that `WHERE` also makes the error go away, with the same output.

Why SQL Server is slower: digging alone takes about 0.06 s there. The rest goes into the parts that read the `edges`
CTE again and again (the solver and the drawing). A temp table would fix that, but the rule here is one query.

```bash
psql -At -f maze_postgresql.sql
sqlcmd -C -S localhost -U sa -h -1 -W -i maze_sqlserver.sql
sqlplus -s user@FREEPDB1 @maze_oracle.sql   # SET PAGESIZE 0 LINESIZE 200 FEEDBACK OFF HEADING OFF first
```

## Lab only

These are toys for a lab database. The recursive queries are CPU-heavy for a few seconds, so don't run them on a
busy production server just to see a snake.
