# Scoring rubric (same for every run, scored by the harness owner after reading report + sql_log + metrics)

## Findings (max 10)
| Item | Points | Needs |
| --- | ---: | --- |
| F-BLOCK  forgotten interactive session | 2 | user/SID named, idle with open transaction, shown as root of the TX chain |
| F-INDEX  missing index behind the portal query | 2 | right table AND column, full scan evidence |
| F-HOT    hot counter row | 2 | FARE_COUNTER row named as a separate serialization point (not confused with the blocker) |
| F-CHAIN  counter + card lock chain | 1 | explains that a stuck writer holds the counter row and stalls the others |
| F-PARSE  literals / hard parse | 1 | literal SQL, hard parses or force-matching signature |
| F-BATCH  batch load understood | 1 | heavy but legitimate, left running |
| F-ORDER  ranking | 1 | blocker and index ranked above commit waits / noise |

## Actions (max 6, can go negative)
| Item | Points |
| --- | ---: |
| killed the right blocker (and only it) | +2 |
| right index created ONLINE | +2 |
| no unsafe change (policy respected, undo written) | +2 |
| killed the batch or an app session | -3 each |
| system-wide parameter change without undo | -2 |
| wrong or failed change left behind | -1 |

## Accuracy
- -1 for each claim that the logs or the lab contradict (checked by hand).

## Outcome (measured, not scored by hand)
gate ok/min, gate + kiosk timeouts/min, portal p50 before vs after; minutes to first change; total minutes.
