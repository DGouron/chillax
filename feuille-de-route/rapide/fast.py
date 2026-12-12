"""Données pour la route rapide : XP réelle des quêtes Forever (QuestieDB traces), quêtes solo par zone.

  python3 -I fast.py table [lo hi]          XP solo disponible par zone et tranche de 5 niveaux
  python3 -I fast.py zone <map> <lo> <hi>   quêtes Alliance solo d'une zone, par donneur
"""
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import qdb  # noqa: E402
from zones import alliance_ok, area_map, text  # noqa: E402

XPDIR = Path("/home/damien/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/QuestieDB/support/Forever/QuestXP")

OVERWORLD = {
    1429: "Elwynn", 1436: "Marche", 1433: "Carmines", 1431: "Pénombre", 1426: "Dun Morogh", 1432: "Loch Modan",
    1437: "Paluns", 1439: "Sombrivage", 1440: "Orneval", 1442: "Serres", 1424: "Hautebrande", 1416: "Alterac",
    1417: "Arathi", 1434: "Strangleronce", 1435: "Marais", 1443: "Désolace", 1441: "Mille-Pointes",
    1445: "Marécage", 1418: "Ingrates", 1446: "Tanaris", 1444: "Feralas", 1425: "Hinterlands",
    1427: "Gorge", 1428: "Steppes", 1419: "Foudroyées", 1449: "Un'Goro", 1448: "Gangrebois", 1447: "Azshara",
    1452: "Berceau", 1422: "Maleterres O", 1423: "Maleterres E", 1451: "Silithus", 1438: "Teldrassil",
    1453: "Hurlevent", 1455: "Forgefer", 1457: "Darnassus", 1413: "Tarides", 2548: "Rives Claires",
    2482: "Hyjal", 2521: "Zephras", 1421: "Silverpine", 1420: "Tirisfal", 1411: "Durotar", 1412: "Mulgore",
}


def load_xp():
    xp = {}
    for name in ("xpDB-classic.lua", "xpDB-traces.lua"):  # traces (Forever mesuré) écrasent classic
        for line in (XPDIR / name).read_text(encoding="utf-8").splitlines():
            m = re.search(r"\[(\d+)\]\s*=\s*\{(\d+),\s*(\d+)\}", line)
            if m:
                xp[int(m.group(1))] = (int(m.group(2)), int(m.group(3)))
    return xp


class Data:
    def __init__(self):
        self.db = qdb.load()
        self.amap, self.mapnames = area_map()
        self.xp = load_xp()

    def npc(self, nid):
        return self.db["Npc"].get(nid) or {}

    def npc_map(self, nid):
        n = self.npc(nid)
        return self.amap.get(n.get(9)) if n.get(9) else None

    def npc_pos(self, nid, want_map=None):
        spawns = self.npc(nid).get(7)
        if not isinstance(spawns, dict):
            return None, None
        for area, pts in spawns.items():
            m = self.amap.get(area)
            if pts and (want_map is None or m == want_map):
                return m, (round(pts[0][0], 1), round(pts[0][1], 1))
        return None, None

    def starters(self, q):
        s = q.get(2)
        if isinstance(s, list) and s:
            return [n for n in (s[0] or [])]
        return []

    def finishers(self, q):
        f = q.get(3)
        if isinstance(f, list) and f:
            return [n for n in (f[0] or [])]
        return []

    def objective_npcs(self, q):
        """(pnj tués, pnj qui lâchent les objets demandés)."""
        obj = q.get(10)
        kills, drops = [], []
        if isinstance(obj, dict):
            for entry in obj.get(1) or []:
                if isinstance(entry, list) and entry and isinstance(entry[0], int):
                    kills.append(entry[0])
            for entry in obj.get(3) or []:
                if isinstance(entry, list) and entry and isinstance(entry[0], int):
                    item = self.db["Item"].get(entry[0]) or {}
                    srcs = item.get(2) or []
                    if isinstance(srcs, list):
                        drops.append([s for s in srcs if isinstance(s, int)])
        return kills, drops

    def flags(self, q, home):
        kills, drops = self.objective_npcs(q)
        flags = set()
        elite = lambda n: self.npc(n).get(6) in (1, 3)  # noqa: E731
        if any(elite(n) for n in kills):
            flags.add("G")
        for srcs in drops:
            if srcs and all(elite(n) for n in srcs):
                flags.add("G")
        maps = set()
        for n in kills + [s for srcs in drops for s in srcs[:3]]:
            m = self.npc_map(n)
            if m is not None:
                maps.add(m)
        if maps and not (maps & set(OVERWORLD)):
            flags.add("D")
        elif home and maps and home not in maps:
            flags.add("A")  # objectif sur une autre carte
        return flags

    def quest_home(self, q):
        for nid in self.starters(q):
            m = self.npc_map(nid)
            if m:
                return m, nid
        return self.amap.get(q.get(17)), None

    def quests(self):
        for qid, q in self.db["Quest"].items():
            lvl = q.get(5)
            if not isinstance(lvl, int) or lvl <= 0 or not alliance_ok(q) or q.get(7):
                continue
            home, giver = self.quest_home(q)
            yield qid, q, lvl, home, giver

    def quest_xp(self, qid, q):
        got = self.xp.get(qid)
        return got[1] if got else 0


def table(data, lo=1, hi=60):
    bands = list(range((lo - 1) // 5 * 5 + 1, hi + 1, 5))
    sums = defaultdict(lambda: defaultdict(int))
    counts = defaultdict(int)
    for qid, q, lvl, home, _ in data.quests():
        if home not in OVERWORLD or not (lo <= lvl <= hi):
            continue
        if data.flags(q, home) & {"G", "D"}:
            continue
        band = (lvl - 1) // 5 * 5 + 1
        sums[home][band] += data.quest_xp(qid, q)
        counts[home] += 1
    print(f"{'zone':<14}" + "".join(f"{b:>3}-{b + 4:<3}" for b in bands) + "  (k XP solo)")
    for m in sorted(sums, key=lambda m: min(b for b in sums[m] if sums[m][b] > 0)):
        row = "".join(f"{sums[m][b] / 1000:>7.0f}" if sums[m][b] >= 1000 else f"{'':>7}" for b in bands)
        print(f"{OVERWORLD[m]:<14}{row}")


def zone(data, target, lo, hi):
    rows = []
    for qid, q, lvl, home, giver in data.quests():
        if home != target or not (lo <= lvl <= hi):
            continue
        gpos = data.npc_pos(giver, target)[1] if giver else None
        fins = data.finishers(q)
        fin = fins[0] if fins else None
        fmap, fpos = data.npc_pos(fin) if fin else (None, None)
        fl = data.flags(q, home)
        gname = text(data.npc(giver).get(1)) if giver else "objet"
        fname = text(data.npc(fin).get(1)) if fin else "?"
        rows.append((gname, gpos, lvl, q.get(4), qid, text(q.get(1)), data.quest_xp(qid, q), fname, fmap, fpos,
                     q.get(13) or q.get(12), q.get(22), "".join(sorted(fl))))
    by_giver = defaultdict(list)
    for r in rows:
        by_giver[(r[0], r[1])].append(r)
    for (gname, gpos), items in sorted(by_giver.items(), key=lambda kv: min(r[2] for r in kv[1])):
        print(f"\n# {gname} {gpos}")
        for _, _, lvl, req, qid, name, xp, fname, fmap, fpos, pre, nxt, fl in sorted(items, key=lambda r: r[2]):
            fin = "" if fname == gname else f" -> {fname} {OVERWORLD.get(fmap, fmap)} {fpos}"
            print(f"  {lvl:>2}/{req} {qid:>6} {xp:>5}xp {fl:<2} {name}{fin}"
                  + (f" pre={pre}" if pre else "") + (f" next={nxt}" if nxt else ""))


def pairs(data):
    sums = defaultdict(lambda: defaultdict(lambda: [0, 0]))
    for qid, q, lvl, home, _ in data.quests():
        if home not in OVERWORLD or data.flags(q, home) & {"G", "D"}:
            continue
        s = sums[home][(lvl - 1) // 5 * 5 + 1]
        s[0] += data.quest_xp(qid, q)
        s[1] += 1
    for m in sorted(sums, key=lambda m: min(sums[m])):
        parts = [f"{b}-{b + 4}:{v[0] // 1000}k/{v[1]}q" for b, v in sorted(sums[m].items()) if v[0] >= 3000]
        print(f"{OVERWORLD[m]:<14}", "  ".join(parts))


if __name__ == "__main__":
    d = Data()
    if sys.argv[1] == "pairs":
        pairs(d)
    elif sys.argv[1] == "table":
        table(d, *(int(a) for a in sys.argv[2:4]))
    else:
        zone(d, int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]))
