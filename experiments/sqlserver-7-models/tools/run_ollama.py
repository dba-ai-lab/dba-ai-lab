"""Send the same case file to local Ollama models, one after another. Saves answers/<model>.md and answers/<model>.json."""
import json, sys, time, pathlib, requests
ROOT = pathlib.Path(__file__).resolve().parent.parent
case = (ROOT / "case" / "case.md").read_text(encoding="utf-8")
for model in sys.argv[1:]:
    t0 = time.time()
    r = requests.post("http://localhost:11434/api/chat", timeout=7200, json={
        "model": model, "stream": False, "messages": [{"role": "user", "content": case}],
        "options": {"temperature": 0.2, "num_ctx": 12288}})
    out = r.json(); sec = time.time() - t0
    name = model.replace(":", "_")
    (ROOT / "answers" / f"{name}.md").write_text(out["message"]["content"], encoding="utf-8")
    meta = dict(model=model, runs_on="local CPU (Ollama)", seconds=round(sec), tokens_in=out.get("prompt_eval_count"),
                tokens_out=out.get("eval_count"))
    (ROOT / "answers" / f"{name}.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    print(json.dumps(meta), flush=True)
