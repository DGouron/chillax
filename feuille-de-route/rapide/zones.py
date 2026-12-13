"""Quêtes Alliance par zone (zone du donneur) et tranche de niveau, d'après QuestieDB Forever."""
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import qdb  # noqa: E402

ZONES = Path("/home/damien/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/QuestieDB/support/Forever/Zones/areaIdToUiMapId.lua")
ALLIANCE = 77


def area_map():
    out, names = {}, {}
    for line in ZONES.read_text(encoding="utf-8").splitlines():
        m = re.match(r"\s*\[(\d+)\]\s*=\s*(\d+),?\s*(?:--\s*(.*))?", line)
        if m:
            out[int(m.group(1))] = int(m.group(2))
            if m.group(3):
                names.setdefault(int(m.group(2)), m.group(3).strip())
    return out, names


def text(v):
    return v.decode("utf-8", "replace") if isinstance(v, (bytes, bytearray)) else v


def alliance_ok(q):
    races = (q.get(6) or 0) & 0xFFFFFFFF
    return races == 0 or races & ALLIANCE


def starter_npcs(q):
    s = q.get(2)
    if isinstance(s, dict):
        return s.get(1) or []
    if isinstance(s, list) and s:
        return s[0] or []
    return []


def quest_map(db, q, amap):
    for npc in starter_npcs(q):
        n = db["Npc"].get(npc)
        if n and n.get(9):
            return amap.get(n[9]), n
    return amap.get(q.get(17)), None


if __name__ == "__main__":
    db = qdb.load()
    amap, names = area_map()
    lo, hi = int(sys.argv[1]), int(sys.argv[2])
    counts = defaultdict(int)
    for qid, q in db["Quest"].items():
        lvl = q.get(5)
        if not isinstance(lvl, int) or not (lo <= lvl <= hi) or not alliance_ok(q) or q.get(7):
            continue
        m, _ = quest_map(db, q, amap)
        counts[m] += 1
    for m, c in sorted(counts.items(), key=lambda kv: -kv[1])[:30]:
        print(m, names.get(m), c)
