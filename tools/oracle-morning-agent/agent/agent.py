"""Oracle morning check agent.

1. Runs read-only DBA checks (checks.py) with a least-privilege account.
2. Rules give each check a status (OK / WARN / CRIT) from the raw numbers.
3. A local LLM (Ollama) reads the results like a DBA: what matters, what is linked, what to do first.
4. Writes an HTML report and mails it.

Nothing leaves this machine: the model runs locally and mail goes to the configured relay.
"""
import datetime as dt
import html
import json
import os
import smtplib
import sys
import time
from email.message import EmailMessage
from pathlib import Path

import oracledb
import requests

from checks import CHECKS

ROOT = Path(__file__).resolve().parent.parent
CFG = json.loads((ROOT / "config.json").read_text(encoding="utf-8"))
for _d in ("logs", "reports"):
    (ROOT / _d).mkdir(exist_ok=True)


def log(msg):
    line = f"{dt.datetime.now():%H:%M:%S}  {msg}"
    print(line, flush=True)
    with open(ROOT / "logs" / f"agent-{dt.date.today():%Y%m%d}.log", "a", encoding="utf-8") as f:
        f.write(line + "\n")


def get_password():
    """Password comes from Windows Credential Manager (keyring), never from the code."""
    import keyring
    pw = keyring.get_password(CFG["keyring_service"], CFG["db_user"])
    if not pw:
        sys.exit("No password in Credential Manager for " + CFG["db_user"])
    return pw


# ---------------------------------------------------------------- 1. collect
def collect():
    con = oracledb.connect(user=CFG["db_user"], password=get_password(), dsn=CFG["dsn"])
    cur = con.cursor()
    results = {}
    for ch in CHECKS:
        t0 = time.time()
        cur.execute(ch["sql"])
        cols = [d[0].lower() for d in cur.description]
        rows = [dict(zip(cols, r)) for r in cur.fetchall()]
        results[ch["id"]] = {"title": ch["title"], "rows": rows}
        log(f"check {ch['id']:<16} {len(rows):>3} rows  {time.time() - t0:.2f}s")
    con.close()
    return results


# ---------------------------------------------------------------- 2. rules
def rate(results):
    """Deterministic status per check. The model explains; it does not decide the colour."""
    r = results
    st = {}
    inst = r["instance"]["rows"][0]
    st["instance"] = "CRIT" if inst["status"] != "OPEN" or inst["open_mode"] != "READ WRITE" else "OK"
    top = max((x["used_pct"] for x in r["tablespaces"]["rows"]), default=0)
    st["tablespaces"] = "CRIT" if top >= 95 else "WARN" if top >= 85 else "OK"
    st["alert_log"] = "WARN" if r["alert_log"]["rows"] else "OK"
    st["jobs"] = "CRIT" if r["jobs"]["rows"] else "OK"
    st["invalid_objects"] = "WARN" if r["invalid_objects"]["rows"] else "OK"
    st["backups"] = "CRIT" if not r["backups"]["rows"] or inst["log_mode"] != "ARCHIVELOG" else "OK"
    waited = max((x["waited_s"] or 0 for x in r["blocking"]["rows"]), default=0)
    st["blocking"] = "CRIT" if waited >= 300 else "WARN" if r["blocking"]["rows"] else "OK"
    st["recent_ddl"] = "WARN" if r["recent_ddl"]["rows"] else "OK"
    st["stale_stats"] = "WARN" if r["stale_stats"]["rows"] else "OK"
    s = r["sessions"]["rows"][0]
    st["sessions"] = "WARN" if s["current_sessions"] > 0.8 * s["sessions_limit"] else "OK"
    return st


# ---------------------------------------------------------------- 3. AI review
PROMPT = """You are a senior Oracle DBA doing the morning check of a production database.
Below are the raw results of this morning's checks (JSON) and the status each check got from fixed rules.
Read them the way an experienced DBA would.

Answer in JSON only, with this shape:
{
  "headline": "one sentence a manager can read",
  "findings": [
    {"check": "<check id>", "severity": "CRIT|WARN", "what": "what you see, with the real numbers",
     "why": "why it matters for the business", "action": "the first thing the DBA should do"}
  ],
  "connections": ["findings that are caused by each other, explained in one sentence each"],
  "first_three": ["the three actions in the order you would do them"]
}

Rules:
- Write exactly one finding for every check whose status is CRIT or WARN. Use that status as the severity. Never change it.
- Leave out checks with status OK.
- Only use facts that are in the data. Do not invent numbers, object names or errors.
- Read each job error on its own. Two failed jobs can have two different causes.

DBA notes for reading the data:
- ORA-01653 / ORA-01654 mean a segment could not grow: the tablespace is full.
- ORA-04063 / ORA-06508 mean PL/SQL code is invalid. Look at invalid_objects and recent_ddl: an object changed
  overnight is the usual cause.
- ORA-12012 only says a scheduler job failed. The real error is in the job details.
- No rows in backups plus log_mode NOARCHIVELOG means the database cannot be restored to a point in time.
- A blocker with status INACTIVE and a large blocker_idle_s is usually an application that forgot to commit.
- Stale statistics on a table that just had big DML can change execution plans.

DATA:
"""


def ask_model(prompt):
    body = {
        "model": CFG["ollama_model"],
        "messages": [{"role": "user", "content": prompt}],
        "format": "json",
        "stream": False,
        "options": {"temperature": 0.2, "num_ctx": 8192},
    }
    t0 = time.time()
    resp = requests.post(CFG["ollama_url"] + "/api/chat", json=body, timeout=1800)
    resp.raise_for_status()
    out = resp.json()
    log(f"ai review by {CFG['ollama_model']} in {time.time() - t0:.0f}s "
        f"({out.get('prompt_eval_count', 0)} tokens in, {out.get('eval_count', 0)} out)")
    return json.loads(out["message"]["content"])


FOLLOW_UP = """You skipped these checks, but their status is not OK: {ids}.
Write one finding for each of them, same JSON shape, key "findings" only.
Use the same DBA notes as before. Only use facts from this data.

DATA:
"""


def ai_review(results, status):
    payload = {k: {"status": status[k], "rows": v["rows"]} for k, v in results.items()}
    ai = ask_model(PROMPT + json.dumps(payload, default=str))
    # the agent checks its own answer: every CRIT / WARN check must have a finding
    for attempt in range(2):
        have = {f.get("check") for f in ai.get("findings", [])}
        missing = [k for k, v in status.items() if v != "OK" and k not in have]
        if not missing:
            break
        log(f"self-check: AI skipped {', '.join(missing)} -> asking again")
        part = {k: payload[k] for k in missing}
        part["instance"] = payload["instance"]
        extra = ask_model(PROMPT.split("DATA:")[0] + FOLLOW_UP.format(ids=", ".join(missing))
                          + json.dumps(part, default=str))
        ai.setdefault("findings", []).extend(f for f in extra.get("findings", []) if f.get("check") in missing)
    have = {f.get("check") for f in ai.get("findings", [])}
    for k, v in status.items():          # still missing: say so plainly, never hide a red check
        if v != "OK" and k not in have:
            ai["findings"].append({"check": k, "severity": v, "what": "The AI gave no comment on this check.",
                                   "why": "Rule status is " + v + ".", "action": "Read the raw rows below."})
    order = {"CRIT": 0, "WARN": 1}
    ai["findings"].sort(key=lambda f: order.get(status.get(f.get("check"), ""), 2))
    for f in ai["findings"]:              # colour always comes from the rules
        f["severity"] = status.get(f.get("check"), f.get("severity"))
    (ROOT / "logs" / "last_ai_answer.json").write_text(json.dumps(ai, indent=1), encoding="utf-8")
    return ai


# ---------------------------------------------------------------- 4. report
COLORS = {"CRIT": "#F0444E", "WARN": "#F2B33D", "OK": "#20D6C7"}


def badge(s):
    return (f'<span style="background:{COLORS.get(s, "#888")};color:#0B1220;font-weight:700;'
            f'padding:2px 8px;border-radius:4px;font-size:12px">{s}</span>')


def table(rows):
    if not rows:
        return '<p style="color:#8A97AB;margin:4px 0 0">no rows</p>'
    cols = list(rows[0].keys())
    head = "".join(f"<th>{html.escape(c)}</th>" for c in cols)
    body = "".join("<tr>" + "".join(f"<td>{html.escape(str(r[c]) if r[c] is not None else '')}</td>"
                                    for c in cols) + "</tr>" for r in rows)
    return f'<table class="raw"><tr>{head}</tr>{body}</table>'


def report(results, status, ai, when):
    inst = results["instance"]["rows"][0]
    overall = "CRIT" if "CRIT" in status.values() else "WARN" if "WARN" in status.values() else "OK"
    n_bad = sum(1 for v in status.values() if v != "OK")
    find = "".join(
        f'<div class="card"><div class="ch">{badge(f.get("severity", ""))} '
        f'<b>{html.escape(results.get(f.get("check"), {}).get("title", f.get("check", "")))}</b></div>'
        f'<p>{html.escape(f.get("what", ""))}</p>'
        f'<p class="why"><b>Why it matters:</b> {html.escape(f.get("why", ""))}</p>'
        f'<p class="act"><b>Do now:</b> {html.escape(f.get("action", ""))}</p></div>'
        for f in ai.get("findings", []))
    conn = "".join(f"<li>{html.escape(c)}</li>" for c in ai.get("connections", []))
    first = "".join(f"<li>{html.escape(c)}</li>" for c in ai.get("first_three", []))
    grid = "".join(f'<tr><td>{badge(status[k])}</td><td>{html.escape(v["title"])}</td>'
                   f'<td style="text-align:right">{len(v["rows"])}</td></tr>' for k, v in results.items())
    raw = "".join(f'<h3>{badge(status[k])} {html.escape(v["title"])}</h3>{table(v["rows"])}'
                  for k, v in results.items())
    return f"""<!doctype html><html><head><meta charset="utf-8">
<title>Morning check {inst['container']} {when:%Y-%m-%d}</title>
<style>
body{{background:#0B1220;color:#F4F6F8;font-family:Segoe UI,Arial,sans-serif;margin:0;padding:28px 36px}}
h1{{font-size:26px;margin:0 0 4px}} h2{{color:#20D6C7;font-size:18px;margin:28px 0 10px}}
h3{{font-size:14px;margin:18px 0 6px}} .sub{{color:#8A97AB;font-size:13px}}
.head{{border-left:6px solid {COLORS[overall]};padding:10px 16px;background:#111B2E;margin:18px 0;font-size:17px}}
.card{{background:#111B2E;border:1px solid #1E2A40;border-radius:8px;padding:12px 16px;margin:10px 0}}
.card p{{margin:6px 0;font-size:14px;line-height:1.45}} .why{{color:#C9D2DE}} .act{{color:#20D6C7}}
table.grid td{{padding:4px 10px;font-size:14px}} table.raw{{border-collapse:collapse;font-size:12px;width:100%}}
table.raw th{{text-align:left;color:#8A97AB;border-bottom:1px solid #1E2A40;padding:4px 6px}}
table.raw td{{border-bottom:1px solid #16213A;padding:4px 6px;font-family:Consolas,monospace;vertical-align:top}}
li{{margin:5px 0;font-size:14px}} .foot{{color:#8A97AB;font-size:12px;margin-top:30px}}
</style></head><body>
<h1>Oracle morning check &middot; {html.escape(inst['container'])} {badge(overall)}</h1>
<div class="sub">{when:%A %d %B %Y, %H:%M} &middot; {html.escape(inst['instance_name'])} {html.escape(inst['version_full'])}
&middot; up since {html.escape(inst['startup_time'])} &middot; {n_bad} of {len(status)} checks need attention</div>
<div class="head">{html.escape(ai.get('headline', ''))}</div>
<h2>Do these first</h2><ol>{first}</ol>
<h2>Check overview</h2><table class="grid">{grid}</table>
<h2>What the AI sees</h2>{find}
<h2>How the problems are linked</h2><ul>{conn}</ul>
<h2>Raw results (from SQL, not from the AI)</h2>{raw}
<div class="foot">Status colours come from fixed rules. Text in "What the AI sees" is written by a local model
({html.escape(CFG['ollama_model'])}) and can be wrong: check the raw results before you act.
Read-only account {html.escape(CFG['db_user'])}.</div>
</body></html>"""


# ---------------------------------------------------------------- 5. mail
def send_mail(html_body, subject, path):
    msg = EmailMessage()
    msg["Subject"], msg["From"], msg["To"] = subject, CFG["mail_from"], ", ".join(CFG["mail_to"])
    msg.set_content("Your mail client does not show HTML. The report is attached.")
    msg.add_alternative(html_body, subtype="html")
    msg.add_attachment(path.read_bytes(), maintype="text", subtype="html", filename=path.name)
    with smtplib.SMTP(CFG["smtp_host"], CFG["smtp_port"], timeout=30) as s:
        if CFG.get("smtp_starttls"):
            s.starttls()
        s.send_message(msg)


def main():
    when = dt.datetime.now()
    log("morning check started")
    results = collect()
    status = rate(results)
    log("rules: " + ", ".join(f"{k}={v}" for k, v in status.items()))
    ai = ai_review(results, status)
    page = report(results, status, ai, when)
    path = ROOT / "reports" / f"morning-check-{when:%Y%m%d-%H%M}.html"
    path.write_text(page, encoding="utf-8")
    log(f"report written: reports/{path.name}")
    overall = "CRIT" if "CRIT" in status.values() else "WARN" if "WARN" in status.values() else "OK"
    n_bad = sum(1 for v in status.values() if v != "OK")
    subject = f"[{overall}] {results['instance']['rows'][0]['container']} morning check {when:%d %b %Y} - {n_bad} checks need attention"
    send_mail(page, subject, path)
    log(f"mail sent to {', '.join(CFG['mail_to'])}: {subject}")


if __name__ == "__main__":
    main()
