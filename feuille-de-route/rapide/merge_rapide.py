"""Range la route Ultra fast (rapide.json) dans plan.json, juste après les alternatives.

  python3 -I merge_rapide.py <repo> <rapide.json>
"""
import json
import sys
from pathlib import Path

repo = Path(sys.argv[1]).resolve()
path = repo / "feuille-de-route/plan.json"
plan = json.loads(path.read_text())
rapide = json.loads(Path(sys.argv[2]).read_text())
ids = set()
for kind in ("phases", "alternatives"):
    for phase in plan.get(kind, []):
        ids.add(phase["id"])
        ids.update(step["id"] for step in phase.get("steps", []))
for phase in rapide:
    for item in [phase] + phase["steps"]:
        assert item["id"] not in ids, f"id en double : {item['id']}"
        ids.add(item["id"])
out = {}
for key, value in plan.items():
    if key == "rapide":
        continue
    out[key] = value
    if key == "alternatives":
        out["rapide"] = rapide
path.write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n")
print("plan.json :", len(rapide), "phases rapides,", sum(len(p["steps"]) for p in rapide), "étapes,",
      sum(len(s["quests"]) for p in rapide for s in p["steps"]), "quêtes")
