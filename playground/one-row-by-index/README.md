# One Row by Index

The SQL behind the "Crystal B-tree" Short: one query, three index blocks, one table block, one row.
The film shows it as a flight through glass. This script lets you watch the same trip in your own database.

Short: [One Row Out of Millions](https://youtube.com/shorts/uyicBmsNVCk) · More 3D films: [3D Database Worlds](https://www.dba-ai-lab.com/2026/12/3d-database-worlds-7-short-films-of.html)

## What it does

1. Creates a scratch table `QJ_EMPLOYEES` with 1,000,000 rows and a primary key.
2. Shows the index `BLEVEL`. 2 means root → branch → leaf, the three levels in the film.
3. Runs `WHERE employee_id = 100` with row source statistics on.
4. Prints the real plan with `DBMS_XPLAN.DISPLAY_CURSOR(format => 'ALLSTATS LAST')`.
5. Splits the ROWID into object, file, block and row with `DBMS_ROWID`.
6. Drops the table.

It writes only its own table and drops it at the end. Run it in a scratch schema, not in production.

## How to run it

```sql
-- sqlplus or SQLcl, connected to a scratch user with CREATE TABLE and some quota
@one-row-by-index.sql
```

`DISPLAY_CURSOR` needs SELECT on `V$SESSION`, `V$SQL`, `V$SQL_PLAN` and `V$SQL_PLAN_STATISTICS_ALL`
(or the `SELECT_CATALOG_ROLE`). Without them step 4 says it cannot find the cursor; the rest still works.

## What I got (Oracle AI Database 26ai Free, Docker)

```
INDEX_NAME          BLEVEL LEAF_BLOCKS   NUM_ROWS
QJ_EMPLOYEES_PK          2        1875    1000000

| Id  | Operation                   | Name            | Starts | E-Rows | A-Rows | Buffers |
|   0 | SELECT STATEMENT            |                 |      1 |        |      1 |       4 |
|   1 |  TABLE ACCESS BY INDEX ROWID| QJ_EMPLOYEES    |      1 |      1 |      1 |       4 |
|*  2 |   INDEX UNIQUE SCAN         | QJ_EMPLOYEES_PK |      1 |      1 |      1 |       3 |

   2 - access("EMPLOYEE_ID"=100)

ROWID              DATA_OBJECT   REL_FILE   BLOCK_NO   ROW_NO
AAAUJcAAYAAA/W7ABj       82524         24     259515       99
```

Three buffers for the index (root, branch, leaf), one more for the table block. Four in total, for a
table of a million rows. Your ROWID will be different: it is the address of the row in your own datafile.

With fewer rows the index may only have two levels (`BLEVEL` 1), and the index part drops to two buffers.
