# The AI session

The agent talked to SQL Server only through SQL MCP Server (Data API builder 2.1.7, role `anonymous`, login `mcp_lab`).
Each question below lists the MCP tool calls it made (replay them with `ai/mcp_call.mjs` and `ai/calls/qN.json`) and its answer.
The numbers in the answers come from those tool results. Questions 1-3 ran after the first app day, question 4 after day 2, question 5 after the restart.

---

## Q1. Which missing indexes should I care about in BikeShareLab?

Tool calls:

- `describe_entities {}`
- `read_records {"entity":"MissingIndexes","orderby":["ImprovementMeasure desc"]}`

Answer:

#### Four suggestions, all on `dbo.Rides`

| # | Equality | Inequality | Include | Seeks | Impact | Score |
|---|---|---|---|---|---|---|
| 7 | BikeId | | all 6 other columns | 605 | 98 % | 69,066 |
| 3 | | StartedAt | StartStation, FareEur | 293 | 87 % | 31,433 |
| 5 | RiderType | StartedAt | DurationMin | 17 | 78 % | 1,745 |
| 1 | | DurationMin, FareEur | EndStation | 1 | 88 % | 110 |

Score = avg query cost × impact × (seeks + scans).

##### What stands out
- **#7** wants every other column of the table in INCLUDE. That's a second copy of Rides.
- **#3** and **#5** both filter on a `StartedAt` range. They overlap.
- **#1** ran once. High impact, but only one run.

These numbers are optimizer estimates made at compile time. Nothing has been measured yet.

**Next step:** look at the queries behind them.

---

## Q2. What queries are asking for them?

Tool calls:

- `read_records {"entity":"MissingIndexQueries","select":"SuggestionId,Executions,AvgQueryCost,AvgImpactPct,QueryText","orderby":["Executions desc"]}`

Answer:

#### Four app screens, four suggestions

| # | Looks like | Runs |
|---|---|---|
| 7 | support screen: last 20 rides of one bike | 605 |
| 3 | ops dashboard: rides and revenue per station, time window | 293 |
| 5 | marketing report: casual riders per day | 17 |
| 1 | one ad-hoc question: long rides per end station | 1 |

##### What the DMV doesn't tell you
- **#7** is wide only because of `SELECT *`. A support screen rarely needs all eight columns.
- **#7** sorts by `StartedAt DESC`, but the suggestion puts StartedAt in INCLUDE, not in the key. The sort isn't part of it.
- **#3** and **#5** read the same `StartedAt` ranges. One index can serve both.

**Next step:** check what indexes Rides already has.

---

## Q3. So what would you actually create?

Tool calls:

- `read_records {"entity":"IndexUsage","filter":"TableName eq 'dbo.Rides'"}`

Answer:

#### Rides has one index: the clustered primary key

917 scans, 0 seeks. Every one of these queries reads the whole table (9.13 MB).

##### What I'd create (you run it, I can only read)
```sql
-- #3 and #5 in one index
CREATE INDEX IX_Rides_StartedAt ON dbo.Rides (StartedAt)
    INCLUDE (StartStation, FareEur, RiderType, DurationMin);
-- #7, narrow, key matches the ORDER BY
CREATE INDEX IX_Rides_BikeId_StartedAt ON dbo.Rides (BikeId, StartedAt DESC);
```
- StartedAt goes first, not RiderType. There are only two rider types, and the dashboard doesn't filter on it at all.
- #7 as suggested copies almost the whole table. The narrow one needs key lookups for 20 rows. Measure both.
- #1: skip. One run doesn't pay for an index every insert has to maintain.

**Before you create anything:** save this list. A new index on Rides clears all missing index rows for that table.

---

## Q4. Are the new indexes worth it after a day of traffic?

Tool calls:

- `read_records {"entity":"IndexUsage","filter":"TableName eq 'dbo.Rides'","select":"IndexName,KeyColumns,IncludedColumns,UserSeeks,UserScans,UserLookups,UserUpdates,SizeMB"}`
- `read_records {"entity":"MissingIndexes","orderby":["ImprovementMeasure desc"]}`

Answer:

#### Yes, both are used

| Index | Seeks | Updates | Size |
|---|---|---|---|
| IX_Rides_BikeId_StartedAt | 602 | 500 | 7.38 MB |
| IX_Rides_StartedAt | 302 | 500 | 7.26 MB |
| clustered PK | 605 lookups | 500 | 9.16 MB |

- The 605 lookups are the support screen fetching the other columns for its 20 rows. That's the price of the narrow index.
- The 500 new rides were written to all three indexes. Every index you add is paid on every insert.

##### One thing looks off
`IX_Rides_BikeId_StartedAt` has two small key columns, but it's **bigger** than `IX_Rides_StartedAt` with one key and four included columns. New rides land all over the BikeId order. I suspect page splits. Check fragmentation.

##### The list is back
- **#19** is #7 again, the wide one. Its cost fell from 1.165 to **0.0702**. The DMV still wants a perfect covering index. I'd leave it.
- **#21** is the one-off analyst query again. One run.

---

## Q5. Anything new in the missing index list?

Tool calls:

- `read_records {"entity":"MissingIndexes"}`
- `read_records {"entity":"IndexUsage","filter":"TableName eq 'dbo.Rides'","select":"IndexName,UserSeeks,UserScans,UserUpdates,SizeMB"}`

Answer:

#### The list is empty, and so is everything else

`MissingIndexes` returned no rows. Every Rides index shows 0 seeks, 0 scans and 0 updates, even the clustered one.

That pattern usually means SQL Server restarted or the database went offline. These DMVs live in memory only.

- Empty doesn't mean "no missing indexes". It means "no data yet".
- Read them again after a full business day, or use Query Store, which keeps missing index information across restarts.
