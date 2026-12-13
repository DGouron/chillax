"""Route rapide générée depuis QuestieDB Forever + XP mesurée.

  python3 -I autoroute.py <skeleton.json> [out.json]

Le squelette liste des phases {id, maps, q:[min,max], box?:[x1,y1,x2,y2], skip?:[ids], add?:[ids]}.
Sortie : résumé par phase (hubs, XP, niveau estimé) et, si out.json est donné, la sélection brute.
"""
import json
import statistics
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import fast  # noqa: E402
from zones import text  # noqa: E402

HUMAN = 1
TO_NEXT = [400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400, 12900, 14400, 16000,
           17700, 19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400,
           50800, 54100, 57600, 61200, 64900, 68700, 72500, 76500, 80600, 84700, 89000, 93300, 97900, 102400,
           107100, 111900, 116800, 121900, 127000, 132300, 137700, 143200, 148800, 154600, 160400, 166400,
           172500, 178700, 185000]
KILL_FACTOR = float(__import__("os").environ.get("KILL", "1.5"))  # quêtes ≈ 2/3 de l'XP en quêtant, le reste vient des monstres tués en route
GRAY = {6: 0.8, 7: 0.6, 8: 0.4, 9: 0.2}


def level_of(total):
    level = 1
    for need in TO_NEXT:
        if total < need:
            return level + total / need
        total -= need
        level += 1
    return 60.0


def quest_value(xp, qlvl, plvl):
    gap = int(plvl) - qlvl
    if gap <= 5:
        return xp
    return int(xp * GRAY.get(gap, 0.1))


class Router:
    def __init__(self):
        self.d = fast.Data()
        self.db = self.d.db
        by_level = defaultdict(list)
        for qid, q, lvl, home, _ in self.d.quests():
            xp = self.d.quest_xp(qid, q)
            if xp:
                by_level[lvl].append(xp)
        self.ref = {lvl: sorted(v)[int(len(v) * 0.8)] for lvl, v in by_level.items() if v}

    def human(self, q):
        races = (q.get(6) or 0) & 0xFFFFFFFF
        return races == 0 or races & HUMAN

    def giver_pos(self, q, maps):
        for nid in self.d.starters(q):
            for m in maps:
                _, pos = self.d.npc_pos(nid, m)
                if pos:
                    return m, pos, text(self.d.npc(nid).get(1)), nid
        s = q.get(2)
        if isinstance(s, list) and len(s) > 1 and s[1]:
            for oid in s[1]:
                obj = self.db["Object"].get(oid) or {}
                spawns = obj.get(4)
                if isinstance(spawns, dict):
                    for area, pts in spawns.items():
                        m = self.d.amap.get(area)
                        if m in maps and pts:
                            return m, (round(pts[0][0], 1), round(pts[0][1], 1)), "objet:" + text(obj.get(1) or b"?"), None
        return None, None, None, None

    def prereqs(self, q):
        single = q.get(13) or []
        group = q.get(12) or []
        return [p for p in (single if isinstance(single, list) else [single]) if isinstance(p, int) and p > 0], \
            [p for p in (group if isinstance(group, list) else [group]) if isinstance(p, int) and p > 0]

    def eligible(self, qid, q, phase):
        lvl = q.get(5)
        if not isinstance(lvl, int) or q.get(7) or q.get(18) or not self.human(q):
            return False
        if not (phase["q"][0] <= lvl <= phase["q"][1]) or (q.get(4) or 0) > phase["q"][1]:
            return False
        home, _ = self.d.quest_home(q)
        if home not in phase["maps"]:
            return False
        flags = self.d.flags(q, home)
        if flags & {"G", "D"}:
            return False
        if "A" in flags and not phase.get("ailleurs"):
            return False
        box = phase.get("box")
        if box:
            _, pos, _, _ = self.giver_pos(q, phase["maps"])
            if not pos or not (box[0] <= pos[0] <= box[2] and box[1] <= pos[1] <= box[3]):
                return False
        return True

    def run(self, skeleton):
        taken = set()
        total = 0
        results = []
        for phase in skeleton:
            skip = set(phase.get("skip", []))
            pool = {}
            for qid, q in self.db["Quest"].items():
                if qid in taken or qid in skip:
                    continue
                if qid in phase.get("add", []) or self.eligible(qid, q, phase):
                    pool[qid] = q
            chosen = set()
            for qid, q in pool.items():
                xp = self.d.quest_xp(qid, q)
                ref = self.ref.get(q.get(5), 1)
                if qid in phase.get("add", []) or xp >= phase.get("ratio", 0.3) * ref:
                    chosen.add(qid)
            # Prérequis : on garde la tête de chaîne si elle est dans la zone, sinon la suite tombe.
            # Une quête écartée ne revient jamais (sinon ajout/retrait en boucle).
            dropped = set()
            changed = True
            while changed:
                changed = False
                for qid in list(chosen):
                    single, group = self.prereqs(pool[qid])
                    ok = True
                    for p in group:
                        if p in taken or p in chosen:
                            continue
                        if p in pool and p not in dropped:
                            chosen.add(p)
                            changed = True
                        else:
                            ok = False
                    if single and not any(p in taken or p in chosen for p in single):
                        cand = [p for p in single if p in pool and p not in dropped]
                        if cand:
                            chosen.add(cand[0])
                            changed = True
                        else:
                            ok = False
                    if not ok:
                        chosen.discard(qid)
                        dropped.add(qid)
                        changed = True
            start = level_of(total)
            hubs = []
            for qid in sorted(chosen, key=lambda i: (pool[i].get(5), i)):
                q = pool[qid]
                m, pos, giver, nid = self.giver_pos(q, phase["maps"])
                xp = self.d.quest_xp(qid, q)
                total += quest_value(xp, q.get(5), level_of(total)) * KILL_FACTOR
                hub = None
                for h in hubs:
                    if pos and h["map"] == m and abs(h["pos"][0] - pos[0]) < 5 and abs(h["pos"][1] - pos[1]) < 5:
                        hub = h
                        break
                if not hub:
                    hub = {"map": m, "pos": pos or (0, 0), "givers": [], "quests": [], "xp": 0}
                    hubs.append(hub)
                if giver and giver not in hub["givers"]:
                    hub["givers"].append(giver)
                hub["quests"].append({"id": qid, "name": text(q.get(1)), "lvl": q.get(5), "req": q.get(4), "xp": xp,
                                      "npc": nid})
                hub["xp"] += xp
            taken |= chosen
            end = level_of(total)
            results.append({"id": phase["id"], "start": round(start, 1), "end": round(end, 1), "hubs": hubs})
        return results


def main():
    skeleton = json.loads(Path(sys.argv[1]).read_text())
    res = Router().run(skeleton)
    for ph in res:
        n = sum(len(h["quests"]) for h in ph["hubs"])
        xp = sum(h["xp"] for h in ph["hubs"])
        qs = [q for h in ph["hubs"] for q in h["quests"]]
        lv = sorted(q["lvl"] for q in qs) or [0]
        reqs = sorted((q["req"] or 0) for q in qs) or [0]
        print(f"== {ph['id']}  niv {ph['start']} → {ph['end']}  {n} quêtes  {xp // 1000}k XP"
              f"  qlvl {lv[0]}-{lv[-1]} méd {lv[len(lv) // 2]}  req {reqs[0]}-{reqs[-1]}  hubs {len(ph['hubs'])}")
        for h in ph["hubs"]:
            names = ", ".join(f"{q['id']}:{q['name'][:22]}({q['lvl']})" for q in h["quests"])
            print(f"   {fast.OVERWORLD.get(h['map'], h['map'])} {h['pos']} [{'; '.join(g[:22] for g in h['givers'][:3])}] "
                  f"{len(h['quests'])}q {h['xp'] // 1000}k: {names}")
    if len(sys.argv) > 2:
        Path(sys.argv[2]).write_text(json.dumps(res, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()
