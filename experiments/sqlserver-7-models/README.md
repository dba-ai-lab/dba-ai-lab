# Same SQL Server case, seven AI models

One hard SQL Server 2022 case (PharmaRx, compat 150) with three real problems, given to seven AI models as the
same case file. Every fix they proposed was run and measured in the lab.

## Lab card

| | |
|---|---|
| **Problem and risk** | One hard SQL Server case (skewed data, a convert problem, a deadlock) given to seven AI models. Risk: a fix that looks right and quietly breaks data. |
| **Environment** | SQL Server 2022 (compat 150), database `PharmaRx`: 1.2M prescriptions, one pharmacy owns 900k. Claude Opus 5.5, Sonnet 5.5, Haiku 5.5, Fable 5.2; gpt-6.2-sol, gpt-5.6-luna; local gemma3:4b via Ollama. |
| **Permission model** | The models only read the case file `case/case.md`; they have no database access. Every proposed fix was run and measured by the DBA in the lab. |
| **Run it** | Build with `lab/01-pharmarx.sql`, evidence in `lab/02` to `lab/05`; ask the models with the commands in **Asking the models** below; measure with `lab/06-measure-fixes.sql` and the other `lab/` scripts in **Measuring the fixes**; scorecard: `python tools\make_compare.py`. |
| **Expected output** | `reports/model-comparison.html`. Slow report (plan cached for pharmacy 517): 300,411 logical reads original, 1,084 with the covering index. |
| **Where the AI was wrong** | gemma3:4b's fix (no stock update in `CancelRx`) gave 0 errors, but stock went 500 to 470: it quietly lost 30 units. |
| **Measured** | Logical reads and CPU per fix, deadlock errors, `XACT_STATE()`, stock before and after. Cost: not measured. |
| **Audit log** | Model answers are in `answers/`, the scorecard in `reports/`. |
| **Rollback** | Not covered; lab only. `lab/01-pharmarx.sql` builds the database. |
| **Do NOT do in production** | Do not apply an AI fix without checking the data afterwards. "0 errors" is not proof. |
| **Links** | [Post](https://www.dba-ai-lab.com/2026/12/seven-ai-models-one-broken-sql-server.html) · [Video](https://youtu.be/5fNhpAfgQzk) · this folder |
| **Last verified** | First run, December 2026. Fresh-clone re-run: pending. |

## The case
- `lab/01-pharmarx.sql` builds the database: 1.2M prescriptions, one pharmacy owns 900k (skew), three procedures.
- Evidence (real runs): `lab/02-evidence-sniffing.sql`, `lab/03-evidence-convert.sql`, `lab/04-night-batch-*.sql`, `lab/05-deadlock-xml.sql`.
- `case/case.md` is the file every model got.

## Asking the models
- Claude (Opus 5.5, Sonnet 5.5, Haiku 5.5, Fable 5.2): Claude Code sub-agents, one per model, allowed to read only the case file.
  From your own terminal: `claude -p --model claude-sonnet-5-5 "$(Get-Content case\case.md -Raw)" > answers\sonnet.md`
- OpenAI (gpt-6.2-sol, gpt-5.6-luna): `Get-Content case\case.md | codex exec -m gpt-6.2-sol -s read-only --ephemeral --skip-git-repo-check -o answers\gpt-6.2-sol.md -`
  Note: Codex follows your `~/.codex/AGENTS.md`; mine says "reply in Turkish", so the case now says "Answer in English".
- Local (Ollama): `python tools\run_ollama.py gemma3:4b qwen3:4b deepseek-r1:8b` (qwen3 and deepseek were stopped: a 15 GB laptop ran out of memory).

## Measuring the fixes
`lab/06-measure-fixes.sql`, `lab/07a-covering.sql`, `lab/08-xact-state*.sql`, `lab/09-fix-procs.sql`, `lab/10-batch-*.sql`.

| Fix for the slow report (plan cached for pharmacy 517) | Logical reads | CPU |
| --- | ---: | ---: |
| original | 300,411 | 1,063 ms |
| OPTIMIZE FOR UNKNOWN | 300,412 | 873 ms |
| compatibility level 160 (PSP) | 300,402 | 875 ms |
| OPTION (RECOMPILE) | 13,887 | 1,107 ms |
| covering index | 1,084 | 243 ms |

varchar parameter: 3,582 -> 6 reads. After the deadlock: XACT_STATE() = -1, @@TRANCOUNT = 1, 29 x error 3930.
Same lock order + XACT_ABORT + ROLLBACK: 0 errors, stock 500 -> 500. gemma3:4b's fix (no stock update in CancelRx): 0 errors, stock 500 -> 470.

Scorecard: `python tools\make_compare.py` -> `reports/model-comparison.html`.
