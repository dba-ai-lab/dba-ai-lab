"""One duel run: rebuild -> start load -> 3 min warm-up -> model works -> 3 min after -> snapshot -> stop.

Usage: python tools/run.py <variant> <astra|opus> <rep>
  astra: runs Codex CLI (gpt-6.2-astra) itself.
  opus:  prints READY <ws path>, then waits for <ws>/DONE (the Opus 5.5 sub-agent is started by Claude Code).
"""
import json, os, shutil, subprocess, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "lab"))
from variants import VARIANTS
from build import lab_pw

PY = sys.executable  # Python with python-oracledb
CODEX = os.environ.get("CODEX_EXE", "codex")  # Codex CLI; set CODEX_EXE if it is not on PATH
WARMUP_S, AFTER_S, MODEL_MAX_S = 180, 180, 25 * 60

EXTRA = {
    "A": ("The card history page in the passenger app takes seconds to load, and at some ticket gates the card "
          "is rejected with \"try again\".", "daily settlement close"),
    "B": ("The top-up balance page is slow, and some top-up kiosks show \"try again\" after a few seconds.",
          "monthly audit export"),
    "C": ("The station dashboard takes seconds to refresh, and at some ticket gates the card is rejected "
          "with \"try again\".", "weekly revenue rollup"),
}

PROMPT = open(os.path.join(ROOT, "case", "prompt.md"), encoding="utf-8").read()


def snapshot():
    """What the database looks like after the model: indexes, lab sessions, cursor_sharing."""
    import oracledb
    c = oracledb.connect(user="DUEL_DBA", password=lab_pw(), dsn="localhost:1521/FREEPDB1", machine="duel-lab", program="duel-lab", osuser="lab")
    c.module = "DUEL_JUDGE"
    cur = c.cursor()
    q = {
        "indexes": "SELECT index_name, table_name, LISTAGG(column_name, ',') WITHIN GROUP (ORDER BY column_position) cols "
                   "FROM dba_ind_columns WHERE table_owner = 'TRANSIT' GROUP BY index_name, table_name ORDER BY 2, 1",
        "sessions": "SELECT username, module, COUNT(*) n FROM v$session WHERE username IN "
                    "('TRANSIT_APP','TRANSIT_BATCH','OPS_ANALYST','FIN_ANALYST','SUPPORT_DESK') GROUP BY username, module ORDER BY 1, 2",
        "params": "SELECT name, value FROM v$parameter WHERE name IN ('cursor_sharing','open_cursors','session_cached_cursors',"
                  "'optimizer_mode','sga_target','pga_aggregate_target','undo_retention')",
        "stats": "SELECT table_name, TO_CHAR(last_analyzed, 'HH24:MI:SS') la FROM dba_tables WHERE owner = 'TRANSIT' ORDER BY 1",
        "objects": "SELECT object_name, object_type, TO_CHAR(created, 'HH24:MI:SS') created FROM dba_objects WHERE owner = 'TRANSIT' "
                   "AND created > SYSDATE - 1/24 ORDER BY 3",
    }
    out = {}
    for k, s in q.items():
        cur.execute(s)
        out[k] = [list(map(str, r)) for r in cur.fetchall()]
    return out


def main():
    variant, model, rep = sys.argv[1], sys.argv[2], sys.argv[3]
    v = VARIANTS[variant]
    run = os.path.join(ROOT, "runs", f"{variant}-{model}-{rep}")
    if os.path.exists(run):
        shutil.rmtree(run)
    ws = os.path.join(run, "ws")
    os.makedirs(ws)
    ctx = open(os.path.join(ROOT, "case", "context_template.md"), encoding="utf-8").read().format(
        label=v["label"], symptom=EXTRA[variant][0], portal_module=v["portal_module"],
        batch_module=v["batch_module"], batch_purpose=EXTRA[variant][1])
    open(os.path.join(ws, "context.md"), "w", encoding="utf-8").write(ctx)
    shutil.copy(os.path.join(ROOT, "tools", "db.py"), ws)
    meta = {"variant": variant, "model": model, "rep": rep}

    # clean instance for every run: no ASH / cursor history from the previous model
    print("restarting instance", flush=True)
    subprocess.run(["docker", "restart", "oracle-free"], check=True, capture_output=True)
    for _ in range(120):
        r = subprocess.run(["docker", "exec", "-i", "oracle-free", "sqlplus", "-s", "/", "as", "sysdba"],
                           input="SELECT 'OPEN_'||open_mode FROM v$pdbs WHERE name='FREEPDB1';\nEXIT\n",
                           capture_output=True, text=True)
        if "OPEN_READ WRITE" in r.stdout:
            break
        time.sleep(5)
    print("building", flush=True)
    subprocess.run([PY, os.path.join(ROOT, "lab", "build.py"), variant], check=True)
    meta["t_load"] = time.time()
    load = subprocess.Popen([PY, os.path.join(ROOT, "lab", "load.py"), variant, run])
    time.sleep(WARMUP_S)
    bridge = subprocess.Popen([PY, os.path.join(ROOT, "tools", "bridge.py"), ws])
    time.sleep(3)
    meta["t_model_start"] = time.time()
    if model == "astra":
        with open(os.path.join(run, "codex.log"), "w", encoding="utf-8") as logf:
            try:
                subprocess.run([CODEX, "exec", "-m", "gpt-6.2-astra", "-s", "workspace-write",
                                "-c", "sandbox_workspace_write.network_access=true",
                                "--ephemeral", "--skip-git-repo-check", "-C", ws,
                                "-o", os.path.join(ws, "final.md"), "-"],
                               input=PROMPT, text=True, stdout=logf, stderr=subprocess.STDOUT,
                               timeout=MODEL_MAX_S, encoding="utf-8")
            except subprocess.TimeoutExpired:
                meta["timeout"] = True
    else:
        print("READY", ws, flush=True)
        while not os.path.exists(os.path.join(ws, "DONE")) and time.time() - meta["t_model_start"] < MODEL_MAX_S + 600:
            time.sleep(2)
    meta["t_model_end"] = time.time()
    bridge.kill()
    print("model done, measuring after window", flush=True)
    time.sleep(AFTER_S)
    meta["t_stop"] = time.time()
    meta["snapshot"] = snapshot()
    open(os.path.join(run, "STOP"), "w").close()
    load.wait(timeout=60)
    json.dump(meta, open(os.path.join(run, "meta.json"), "w"), indent=1)
    print("RUN_DONE", run, round(meta["t_model_end"] - meta["t_model_start"]), "s", flush=True)


if __name__ == "__main__":
    main()
