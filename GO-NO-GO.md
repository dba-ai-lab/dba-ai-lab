# Production Go/No-Go

A series that answers one question per chapter: **can this AI-assisted DBA task run in production?**

Every chapter runs the same five tests and ends with one decision. Chapters link to the lab (code), the blog post and the video under the same number.

## The five tests

| Test | Question | Result |
|---|---|---|
| Permissions | Does it run with the least privilege, and what happens if it asks for more? | Pass / Fail / Not tested |
| Audit | Can you see afterwards what it read, wrote and why? | Pass / Fail / Not tested |
| Cost | What did the run cost (tokens, time, DB load), measured? | Pass / Fail / Not tested |
| Failure behavior | What does it do when the model is wrong, slow or unavailable? | Pass / Fail / Not tested |
| Rollback | Can every change be undone, and did you test the undo? | Pass / Fail / Not tested |

## Decision

- **Go**: all five tests Pass.
- **Go, with conditions**: no Fail, but at least one Not tested. The conditions are written in the chapter.
- **No-Go**: at least one Fail.

Rules: never write Pass for a test that was not run. Never write a number that was not measured. Production credentials and real customer data are never used in labs.

## Chapters

| # | Question | Lab | Decision |
|---|---|---|---|
| 1 | Can an AI get read-only access to a production database? | planned | - |
| 2 | Audit trail and approval gates | planned | - |
| 3 | AI cost and budget alarms | planned | - |
| 4 | Agent permission model | planned | - |

Template for a single lab: [TEMPLATE.md](TEMPLATE.md)
