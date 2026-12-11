# Lab card template

Every lab README gets this card right after its intro. Copy it, fill every row, and never write a number that was not measured.
If a row does not apply, write "Not covered". "None in this run" is a valid answer for where the AI was wrong.

```markdown
## Lab card

| | |
|---|---|
| **Problem and risk** | One paragraph: what question, what could go wrong |
| **Environment** | Product, version, container, database, data (synthetic?), AI model |
| **Permission model** | Which user, what it can and cannot do. Read-only? If not, why |
| **Run it** | One command, or a pointer to the exact **Run it** section in this README |
| **Expected output** | The file or result you should get, with the key numbers |
| **Where the AI was wrong** | The mistake and how it was caught |
| **Measured** | What was measured (reads, time, size). Cost: measured, or "not measured" |
| **Audit log** | Where the AI's SQL and answers are kept |
| **Rollback** | How to undo or clean up (exact commands or section) |
| **Do NOT do in production** | Short list |
| **Links** | Blog post, video, this folder |
| **Last verified** | Date of the last full re-run from a fresh clone, product and version |
```

`Last verified` means a real re-run. If the lab was only run once, write "First run, <month year>. Fresh-clone re-run: pending."
