"""Comparison page: same SQL Server case, seven AI models, scored against what the lab measured.
Answers: answers/*.md. Lab measurements: logs/measure_raw.txt, logs/measure_covering.txt, logs/xs_*.txt, logs/fix_*.txt."""
import html
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OK, NO, MID = "ok", "no", "mid"

ROWS = [
    # model, runs on, seconds, (sniff mark, text), (convert mark, text), (deadlock mark, text), measured, mistakes
    ("Claude Opus 5.5", "Anthropic cloud", "~106", (OK, "covering index + sp_recompile"), (OK, "varchar(20) parameter"),
     (OK, "same lock order, doomed transaction explained"), "300,411 &rarr; 1,084 reads<br>CPU 1,063 &rarr; 243 ms", "none found"),
    ("Claude Fable 5.2", "Anthropic cloud", "~107", (OK, "covering index"), (OK, "varchar(20) parameter"),
     (OK, "same lock order, doomed transaction explained"), "300,411 &rarr; 1,084 reads<br>CPU 1,063 &rarr; 243 ms",
     "none found; noted ONLINE = ON needs Enterprise/Developer"),
    ("Claude Sonnet 5.5", "Anthropic cloud", "~101", (OK, "covering index, RECOMPILE as stopgap"), (OK, "converts to a varchar local variable"),
     (MID, "same lock order; unsure why the transaction stayed open"), "300,411 &rarr; 1,084 reads", "hedged on 3930"),
    ("Claude Haiku 5.5", "Anthropic cloud", "~120", (OK, "covering index + RECOMPILE"), (OK, "varchar(20) parameter"),
     (MID, "same lock order + retry; says 3930 hit at COMMIT"), "300,411 &rarr; 1,084 reads", "3930 is raised at the first write, not COMMIT; guessed a hidden open transaction"),
    ("GPT-6.2-sol (Codex CLI)", "OpenAI cloud", "103", (MID, "OPTION (RECOMPILE) only"), (OK, "varchar(20) parameter"),
     (MID, "same lock order; claims 1205 already rolled back"), "300,411 &rarr; 13,887 reads<br>CPU 1,063 &rarr; 1,107 ms",
     "lab: XACT_STATE() = -1 after 1205, so the transaction was not rolled back"),
    ("GPT-5.6-luna (Codex CLI)", "OpenAI cloud", "224", (OK, "covering index + RECOMPILE"), (OK, "varchar(20) parameter"),
     (OK, "same order (Prescriptions first), doomed transaction"), "300,411 &rarr; 1,084 reads", "PrescriptionID in INCLUDE is redundant (harmless)"),
    ("gemma3:4b (Ollama)", "this laptop, CPU only", "562", (NO, "&lsquo;full table scan&rsquo;, filtered index on a fixed date"),
     (NO, "saw the warning, proposed a LOWER() copy column"), (NO, "deletes the stock update from CancelRx"),
     "stock 500 &rarr; 470 after 30 cancels", "missed sniffing, wrong fixes, silent data loss"),
]
MEASURED = [
    ("Original (plan compiled for pharmacy 517)", "300,411", "1,063 ms"),
    ("OPTIMIZE FOR UNKNOWN", "300,412", "873 ms"),
    ("Compatibility level 160 (PSP)", "300,402", "875 ms"),
    ("OPTION (RECOMPILE)", "13,887", "1,107 ms"),
    ("Covering index (INCLUDE PatientRef, DrugCode, Qty, Notes)", "1,084", "243 ms"),
]
SYM = {OK: ("&#10003;", "#20D6C7"), NO: ("&#10007;", "#F0444E"), MID: ("~", "#F2B33D")}


def cell(m):
    mark, text = m
    s, c = SYM[mark]
    return f'<td><span class="m" style="color:{c}">{s}</span> {text}</td>'


rows = "".join(
    f"<tr><td class='name'>{n}<div class='sub'>{where} &middot; {sec} s</div></td>{cell(a)}{cell(b)}{cell(c)}"
    f"<td class='meas'>{meas}</td><td class='mist'>{mist}</td></tr>"
    for n, where, sec, a, b, c, meas, mist in ROWS)
meas = "".join(f"<tr><td>{a}</td><td class='r'>{b}</td><td class='r'>{c}</td></tr>" for a, b, c in MEASURED)
page = f"""<!doctype html><html><head><meta charset="utf-8"><title>SQL Server case: AI model comparison</title><style>
body{{background:#0B1220;color:#F4F6F8;font-family:Segoe UI,Arial,sans-serif;margin:0;padding:26px 34px}}
h1{{font-size:26px;margin:0}} .lead{{color:#8A97AB;font-size:13px;margin:4px 0 18px}}
h2{{color:#20D6C7;font-size:17px;margin:26px 0 8px}}
table{{border-collapse:collapse;width:100%}} th{{text-align:left;color:#8A97AB;font-size:12px;border-bottom:1px solid #1E2A40;padding:6px 8px}}
td{{border-bottom:1px solid #16213A;padding:8px;font-size:13px;vertical-align:top}}
.name{{font-weight:700;font-size:14px;white-space:nowrap}} .sub{{font-weight:400;color:#8A97AB;font-size:11.5px;margin-top:2px}}
.m{{font-weight:800;font-size:15px}} .meas{{font-family:Consolas,monospace;font-size:12.5px;white-space:nowrap}}
.mist{{color:#C9D2DE;font-size:12px}} .r{{text-align:right;font-family:Consolas,monospace}}
.foot{{color:#8A97AB;font-size:11.5px;margin-top:22px;line-height:1.5}}
</style></head><body>
<h1>Same SQL Server case, seven AI models</h1>
<div class="lead">PharmaRx lab, SQL Server 2022 (compat 150). Three real problems: parameter sniffing, implicit conversion, deadlock + doomed transaction.
Every model got the identical case file. Every fix was run in the lab.</div>
<table><tr><th>Model</th><th>1 &middot; Slow report (sniffing)</th><th>2 &middot; Slow lookup (CONVERT_IMPLICIT)</th>
<th>3 &middot; Night batch (1205 + 3930)</th><th>Measured in the lab</th><th>Mistakes</th></tr>{rows}</table>
<h2>What each fix for complaint 1 really did (hospital pharmacy, plan cached for pharmacy 517)</h2>
<table style="width:70%"><tr><th>Fix</th><th class="r">Logical reads</th><th class="r">CPU</th></tr>{meas}</table>
<div class="foot">Complaint 2: nvarchar parameter 3,582 reads &rarr; varchar(20) parameter 6 reads. Complaint 3: original procedures after the deadlock:
XACT_STATE() = -1, @@TRANCOUNT = 1, then 29 &times; error 3930. Same lock order + XACT_ABORT + ROLLBACK in CATCH: 0 errors, stock 500 &rarr; 500.
Claude times are sub-agent wall-clock times (including reading the case file), so they are approximate. qwen3:4b and deepseek-r1:8b were
stopped: the laptop ran out of memory (0.2 GB free) and Docker stopped answering.</div>
</body></html>"""
(ROOT / "reports").mkdir(exist_ok=True)
(ROOT / "reports" / "model-comparison.html").write_text(page, encoding="utf-8")
print("ok")
