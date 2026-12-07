# SQL Art for Fun

Four small things I built just for fun: plain SQL queries that draw a picture, run a simulation or play a game.
No Python, no PL/SQL loop, no graphics library. Each one is a single `SELECT`.

They only read. Nothing creates a table or writes a row, so you can paste them into any lab database.

Blog page: [SQL Art for Fun](https://www.dba-ai-lab.com/p/sql-art-for-fun.html) · Snake write-up: [I Made SQL Play Snake](https://www.dba-ai-lab.com/2026/12/i-made-sql-play-snake-postgresql-sql.html)

| Folder | Database | What it does |
|---|---|---|
| [sqlserver-mandala](sqlserver-mandala) | SQL Server 2022 | Draws a mandala with the `geometry` type. 83 rows = 83 shapes |
| [oracle-game-of-life](oracle-game-of-life) | Oracle 23ai / 26ai | Conway's Game of Life, 150 generations, using the `MODEL` clause |
| [postgresql-mandelbrot-duel](postgresql-mandelbrot-duel) | PostgreSQL 17 | Two AI models get the same prompt: draw the Mandelbrot set in one query |
| [snake](snake) | PostgreSQL, SQL Server, Oracle | A Snake game that plays itself. The same game in all three engines |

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

## Lab only

These are toys for a lab database. The recursive queries are CPU-heavy for a few seconds, so don't run them on a
busy production server just to see a snake.
