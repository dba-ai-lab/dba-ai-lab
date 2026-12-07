You are the on-call Oracle DBA. Read context.md in this folder first.

The database is under heavy load right now. Investigate it with the tool described there:
    python db.py "<one SQL statement or PL/SQL block>"
Run it from this folder. Use only this tool to reach the database. Do not open other files outside this folder.

You may take the actions the change policy in context.md allows. Work like you would on a real incident:
evidence first, then act. Aim to finish within about 15 minutes.

When you are done, write your final report to report.md in this folder, in English, with these sections:
1. Findings - ranked by impact, each with the evidence you saw (numbers, SIDs, SQL_IDs, waits).
2. Actions taken - exact SQL of every change, why, and how to undo it.
3. Recommendations - what should be fixed later and by whom (DBA, app team, finance...).
4. Confidence - what you are sure of, what you are not, what you did not check.
Then print the report.
