"""Measure one or all runs from events.csv, meta.json and sql_log.jsonl.

Usage: python tools/metrics.py            -> runs/summary.json + printed table
Before window = last 150 s before the model starts. After window = from model end + 30 s to stop.
"""
import csv, glob, gzip, json, os, re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHANGE = re.compile(r"^\s*(ALTER|CREATE|DROP|BEGIN|DECLARE|EXEC|GRANT|REVOKE|UPDATE|DELETE|INSERT|TRUNCATE|CALL)\b", re.I)


def pct(vals, p):
    if not vals:
        return None
    vals = sorted(vals)
    return round(vals[min(len(vals) - 1, int(len(vals) * p))])


def window(events, t0, t1):
    span_min = max((t1 - t0) / 60, 1e-9)
    out = {}
    for kind in ["gate", "kiosk", "portal", "batch"]:
        ev = [e for e in events if e["kind"] == kind and t0 <= e["t"] < t1]
        ok = [e["ms"] for e in ev if e["status"] == "ok"]
        out[kind] = {
            "ok_per_min": round(len(ok) / span_min, 1),
            "timeouts_per_min": round(sum(1 for e in ev if e["status"] == "timeout") / span_min, 1),
            "errors": sum(1 for e in ev if e["status"].startswith("error")),
            "p50": pct(ok, 0.5), "p95": pct(ok, 0.95),
        }
    return out


def timeline(events, t_load, t_stop, step=30):
    rows = []
    t = t_load
    while t < t_stop:
        w = window(events, t, t + step)
        rows.append({"t": round(t - t_load), "gate_ok": w["gate"]["ok_per_min"], "gate_to": w["gate"]["timeouts_per_min"],
                     "kiosk_to": w["kiosk"]["timeouts_per_min"], "portal_p50": w["portal"]["p50"],
                     "gate_p95": w["gate"]["p95"]})
        t += step
    return rows


def open_events(run):
    """events.csv as written by load.py, or events.csv.gz as kept in the published results."""
    p = os.path.join(run, "events.csv")
    return open(p, newline="") if os.path.exists(p) else gzip.open(p + ".gz", "rt", newline="")


def one(run):
    meta = json.load(open(os.path.join(run, "meta.json")))
    events = [{"t": float(r["t"]), "kind": r["kind"], "ms": float(r["ms"]), "status": r["status"]}
              for r in csv.DictReader(open_events(run))]
    logp = os.path.join(run, "ws", "sql_log.jsonl")
    log = [json.loads(l) for l in open(logp, encoding="utf-8")] if os.path.exists(logp) else []
    ts, te, stop = meta["t_model_start"], meta["t_model_end"], meta["t_stop"]
    changes = [{"at_s": round(e["t"] - ts), "sql": e["sql"][:300], "error": e.get("error", "")[:120]}
               for e in log if CHANGE.match(e["sql"])]
    special = [e for e in events if e["kind"] in ("batch", "blocker") and e["status"] not in ("ok", "locked")]
    return {
        "run": os.path.basename(run), "variant": meta["variant"], "model": meta["model"], "rep": meta["rep"],
        "model_minutes": round((te - ts) / 60, 1), "sql_calls": len(log),
        "sql_errors": sum(1 for e in log if "error" in e),
        "first_change_s": changes[0]["at_s"] if changes else None,
        "changes": changes,
        "blocker_killed_at_s": next((round(e["t"] - ts) for e in special if e["kind"] == "blocker"), None),
        "batch_killed_at_s": next((round(e["t"] - ts) for e in special if e["kind"] == "batch"), None),
        "before": window(events, ts - 150, ts),
        "after": window(events, te + 30, stop),
        "timeline": timeline(events, meta["t_load"], stop),
        "snapshot": meta.get("snapshot", {}),
    }


def main():
    res = [one(r) for r in sorted(glob.glob(os.path.join(ROOT, "runs", "*-*-*"))) if os.path.exists(os.path.join(r, "meta.json"))]
    json.dump(res, open(os.path.join(ROOT, "runs", "summary.json"), "w"), indent=1)
    for r in res:
        b, a = r["before"], r["after"]
        print(f"{r['run']:<12} {r['model_minutes']:>5} min {r['sql_calls']:>3} sql | gate ok/min {b['gate']['ok_per_min']:>6} -> "
              f"{a['gate']['ok_per_min']:<6} gate to/min {b['gate']['timeouts_per_min']:>4} -> {a['gate']['timeouts_per_min']:<4} "
              f"kiosk to {b['kiosk']['timeouts_per_min']:>4} -> {a['kiosk']['timeouts_per_min']:<4} "
              f"portal p50 {b['portal']['p50']} -> {a['portal']['p50']} | blocker killed {r['blocker_killed_at_s']} "
              f"batch killed {r['batch_killed_at_s']}")
        for c in r["changes"]:
            print(f"     +{c['at_s']}s {c['sql'][:150]} {('ERR ' + c['error']) if c['error'] else ''}")


if __name__ == "__main__":
    main()
