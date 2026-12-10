"""Count acknowledged commits that are missing after each restore."""
import json, sys
from pathlib import Path
out = Path(sys.argv[1])
tdel = (out / "tdel.txt").read_text().strip()
t0 = (out / "t0.txt").read_text().strip()
acked = []
for line in (out / "acked.log").read_text().splitlines():
    if "|" in line:
        i, ts = line.split("|")[:2]
        acked.append((int(i), ts))
before = [a for a in acked if a[1] < tdel]
after = [a for a in acked if a[1] >= tdel]
res = dict(t0=t0, deletion=tdel, acked_total=len(acked), acked_before_deletion=len(before),
           acked_after_deletion=len(after), writer_errors=len((out / "errors.log").read_text().splitlines()) if (out / "errors.log").exists() else 0)
for name in ("copy", "archive", "stream"):
    f = out / f"ids_{name}.txt"
    if not f.exists():
        continue
    have = {int(x) for x in f.read_text().split() if x.strip().isdigit()}
    lost = [a for a in before if a[0] not in have]
    res[name] = dict(rows=len(have), lost_before_deletion=len(lost),
                     lost_window=[lost[0][1], lost[-1][1]] if lost else None,
                     restore_seconds=float((out / f"secs_{name}.txt").read_text()))
print(json.dumps(res, indent=1))
