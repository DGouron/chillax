"""Livres de bibliothèque de Forever → plan.json["livres"].

Sources :
- QuestieDB Forever (cache qdb3.pickle via rapide/qdb.py) : une quête par livre rendue au bibliothécaire, l'objet-livre
  en objectif, l'objet du décor qui le donne et ses positions (déjà dans le cadre de cartes Forever) ; les quêtes de
  palier et leurs récompenses.
- Wowhead Forever FR (nether.wowhead.com/forever/fr/tooltip) : noms français des livres, objets du décor, paliers et
  récompenses, stats des récompenses. Les réponses sont gardées dans wowhead-fr.json (versionné), donc une
  reconstruction ne refait des requêtes que pour un id nouveau.
- XP de quête mesurée en jeu (QuestieDB support/Forever/QuestXP/xpDB-traces.lua) ; un livre sans mesure prend celle
  d'un livre du même niveau.

Usage : python3 -I feuille-de-route/livres/build_livres.py [chemin/vers/qdb3.pickle]
"""
import html
import json
import pickle
import re
import sys
import time
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT / "rapide"))
import qdb  # noqa: E402
import zones  # noqa: E402

PLAN = ROOT / "plan.json"
CACHE = HERE / "wowhead-fr.json"
XP_TRACES = qdb.TOC.parent / "support" / "Forever" / "QuestXP" / "xpDB-traces.lua"

GARION, JENNEA = 211033, 5497
# Paliers : nombre de livres rendus (cumulé). QuestieDB ne dit que celui de 25 (texte de la quête) ;
# 10, 20 et 35 viennent des guides (Warcraft Tavern, Wowhead), comme les récompenses du palier 35 que
# QuestieDB ne rattache à aucune quête.
PALIERS = [
    {"quete": 78150, "livres": 10, "pnj": "garion"},
    {"quete": 79536, "livres": 20, "pnj": "garion"},
    {"quete": 82208, "livres": 25, "pnj": "garion"},
    {"quete": 84394, "livres": 35, "pnj": "jennea", "recompenses": [281637, 277202, 281636],
     "note": "Palier et récompenses d'après les guides : QuestieDB ne les relie pas encore."},
]
# Ce que QuestieDB ne sait pas.
NOTES = {
    79094: "En plein Orgrimmar : ville de la Horde.",
    79953: "Emplacement inconnu : ni QuestieDB ni les guides ne le donnent encore.",
}
# Noms de zone du plan (gisements, phases) ; complétés ici pour les cartes hors route.
ZONES_FR = {
    1413: "Les Tarides", 1416: "Montagnes d'Alterac", 1417: "Hautes-terres Arathies", 1418: "Terres ingrates",
    1419: "Terres foudroyées", 1420: "Clairières de Tirisfal", 1421: "Forêt des Pins-Argentés",
    1422: "Maleterres de l'Ouest", 1423: "Maleterres de l'Est", 1425: "Les Hinterlands",
    1427: "Gorge des Vents brûlants", 1428: "Steppes ardentes", 1429: "Forêt d'Elwynn", 1431: "Bois de la Pénombre",
    1432: "Loch Modan", 1434: "Strangleronce", 1435: "Marais des Chagrins", 1436: "Marche de l'Ouest",
    1437: "Les Paluns", 1439: "Sombrivage", 1441: "Mille pointes", 1442: "Les Serres-Rocheuses", 1443: "Désolace",
    1444: "Féralas", 1445: "Marécage d'Âprefange", 1446: "Tanaris", 1447: "Azshara", 1448: "Gangrebois",
    1452: "Berceau-de-l'Hiver", 1453: "Hurlevent", 1454: "Orgrimmar", 1455: "Forgefer",
}


def text(v):
    return v.decode("utf-8", "replace") if isinstance(v, (bytes, bytearray)) else v


def load_db(path):
    if path:
        return pickle.loads(Path(path).read_bytes())
    return qdb.load()


# --- Wowhead FR --------------------------------------------------------------------------

def wowhead(cache, kind, eid):
    key = f"{kind}/{eid}"
    if key not in cache:
        req = urllib.request.Request(f"https://nether.wowhead.com/forever/fr/tooltip/{kind}/{eid}",
                                     headers={"User-Agent": "Mozilla/5.0"})
        cache[key] = json.loads(urllib.request.urlopen(req, timeout=20).read())
        time.sleep(0.3)
    return cache[key]


def strip(fragment):
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", "", fragment))).strip()


def parse_reward(tip):
    """Infobulle Wowhead d'une récompense → emplacement, type, stats et effets en clair."""
    raw = tip.get("tooltip") or ""
    out = {}
    slot = re.search(r'<table width="100%"><tr><td>([^<]*)</td><th>(.*?)</th>', raw)
    if slot:
        out["emplacement"] = strip(slot.group(1))
        kind = strip(slot.group(2))
        if kind:
            out["type"] = kind
    stats = []
    dmg = re.search(r"<!--dmg-->([^<]*)", raw)
    if dmg:
        stats.append(strip(dmg.group(1)))
    speed = re.search(r"<!--spd-->([\d.,]+)", raw)
    if speed:
        stats.append("vitesse " + speed.group(1))
    armor = re.search(r"<!--amr-->([^<]*)", raw)
    if armor:
        stats.append(strip(armor.group(1)))
    block = re.search(r"Bloquer\s*:\s*(\d+)", html.unescape(raw).replace("\xa0", " "))
    if block:
        stats.append("Bloquer : " + block.group(1))
    for value in re.findall(r"<!--stat\d+-->([^<]*)", raw):
        stats.append(strip(value))
    out["stats"] = stats
    effects = [strip(m) for m in re.findall(r'<span class="q2">(.*?)</span><!--itemEffects', raw)]
    if effects:
        out["effets"] = effects
    level = re.search(r"<!--rlvl-->(\d+)", raw)
    if level:
        out["niveau"] = int(level.group(1))
    out["valeurs"], short = values(out)
    out["resume"] = " · ".join([out.get("type") or out.get("emplacement") or "Objet"] + short)
    return out


def values(reward):
    """Chiffres comparables (pour conseiller une récompense selon la classe) et libellés courts des effets."""
    vals, short = {}, []
    if reward.get("type") == "Bouclier":
        vals["Bouclier"] = 1
    for line in reward.get("stats", []):
        m = re.match(r"\+(\d+) (.+)$", line)
        if m:
            vals[m.group(2)] = int(m.group(1))
            short.append(line)
            continue
        m = re.match(r"(Armure|Bloquer) : (\d+)$", line)
        if m:
            vals[m.group(1)] = int(m.group(2))
            short.append(line.replace(" : ", " "))
            continue
        short.append(line)
    for effect in reward.get("effets", []):
        both = re.search(r"soins d.un maximum de (\d+) et les dégâts d.un maximum de (\d+)", effect)
        number = re.search(r"(\d+)", effect)
        if "Défense" in effect and number:
            vals["Défense"] = int(number.group(1))
            short.append(f"+{number.group(1)} Défense")
        elif both:
            vals["soins"], vals["dégâts des sorts"] = int(both.group(1)), int(both.group(2))
            short.append(f"+{both.group(1)} soins, +{both.group(2)} dégâts des sorts")
        elif "soins" in effect and "dégâts" in effect and number:
            vals["soins"] = vals["dégâts des sorts"] = int(number.group(1))
            short.append(f"+{number.group(1)} soins et dégâts des sorts")
        elif "feu" in effect and number:
            vals["dégâts de feu"] = int(number.group(1))
            short.append(f"+{number.group(1)} dégâts de feu")
        else:
            short.append(re.sub(r"^Équipée? ?: ", "", effect))
    return vals, short


# --- Données ---------------------------------------------------------------------------------

def measured_xp():
    out = {}
    if XP_TRACES.exists():
        for m in re.finditer(r"QuestXP\.db\[(\d+)\]\s*=\s*\{(\d+),\s*(\d+)\}", XP_TRACES.read_text(encoding="utf-8")):
            out[int(m.group(1))] = int(m.group(3))
    return out


def objective_items(quest):
    obj = quest.get(10)
    if isinstance(obj, dict):
        return [entry[0] for entry in obj.get(3) or []]
    return []


def main():
    db = load_db(sys.argv[1] if len(sys.argv) > 1 else None)
    cache = json.loads(CACHE.read_text(encoding="utf-8")) if CACHE.exists() else {}
    area_map, _ = zones.area_map()
    Q, I, O, N = db["Quest"], db["Item"], db["Object"], db["Npc"]
    xp = measured_xp()
    tier_ids = {p["quete"] for p in PALIERS}

    # Récompenses rattachées par QuestieDB (champ questRewards des objets).
    rewards = {}
    for iid, item in I.items():
        for qid in item.get(6) or []:
            if qid in tier_ids:
                rewards.setdefault(qid, []).append(iid)

    def npc_place(nid, key):
        npc = N[nid]
        spawns = npc.get(7) or {}
        area, points = next(iter(spawns.items()))
        x, y = points[0][:2]
        return {"npc": nid, "nom": text(npc.get(1)), "map": area_map[area], "x": x, "y": y,
                "zone": "Hurlevent · quartier des Mages", "id": key}

    pnj = {"garion": npc_place(GARION, "garion"), "jennea": npc_place(JENNEA, "jennea")}

    quest_ids = set()
    for nid in (GARION, JENNEA):
        quest_ids |= set(N[nid].get(10) or []) | set(N[nid].get(11) or [])
    books = []
    for qid in sorted(quest_ids):
        quest = Q.get(qid)
        if not quest or quest.get(17) != -284 or qid in tier_ids:
            continue
        items = objective_items(quest)
        if not items:
            continue
        iid = items[0]
        item = I.get(iid, {})
        finishers = (quest.get(3) or [[]])[0] or [GARION]
        book = {
            "quete": qid,
            "objet": iid,
            "nom": wowhead(cache, "item", iid).get("name") or text(item.get(1)),
            "en": text(item.get(1)),
            "niveau": quest.get(5),
            "pnj": "jennea" if JENNEA in finishers else "garion",
        }
        spots = []
        for oid in item.get(3) or []:
            obj = O.get(oid, {})
            source = wowhead(cache, "object", oid).get("name") or text(obj.get(1))
            book.setdefault("source", source)
            for area, points in (obj.get(4) or {}).items():
                for point in points:
                    spots.append((area_map.get(area), round(point[0], 1), round(point[1], 1)))
        # Un même objet a parfois plusieurs points collés (35.4 / 35.6) : un par carte et par 2 %.
        kept = []
        for spot in spots:
            if spot[0] and not any(k[0] == spot[0] and abs(k[1] - spot[1]) < 2 and abs(k[2] - spot[2]) < 2 for k in kept):
                kept.append(spot)
        if kept:
            book["map"], book["x"], book["y"] = kept[0]
            book["zone"] = ZONES_FR.get(kept[0][0])
            if len(kept) > 1:
                book["autres"] = [{"map": m, "x": x, "y": y, "zone": ZONES_FR.get(m)} for m, x, y in kept[1:]]
        if qid in xp:
            book["xp"] = xp[qid]
        if qid in NOTES:
            book["note"] = NOTES[qid]
        books.append(book)

    # XP manquante : celle d'un livre du même niveau.
    by_level = {}
    for book in books:
        if "xp" in book:
            by_level.setdefault(book["niveau"], book["xp"])
    for book in books:
        if "xp" not in book and book["niveau"] in by_level:
            book["xp"] = by_level[book["niveau"]]
    books.sort(key=lambda b: (b["niveau"] or 0, b.get("zone") or "~", b["nom"]))

    paliers = []
    for spec in PALIERS:
        qid = spec["quete"]
        quest = Q.get(qid, {})
        palier = {
            "quete": qid,
            "livres": spec["livres"],
            "requis": quest.get(4) or 1,
            "nom": wowhead(cache, "quest", qid).get("name") or text(quest.get(1)),
            "pnj": spec["pnj"],
            "recompenses": [],
        }
        if spec.get("note"):
            palier["note"] = spec["note"]
        for iid in spec.get("recompenses") or sorted(rewards.get(qid, [])):
            tip = wowhead(cache, "item", iid)
            reward = {"id": iid, "nom": tip.get("name") or text(I.get(iid, {}).get(1)), "qualite": tip.get("quality")}
            reward.update(parse_reward(tip))
            reward.setdefault("niveau", I.get(iid, {}).get(10) or palier["requis"])
            palier["recompenses"].append(reward)
        paliers.append(palier)

    CACHE.write_text(json.dumps(cache, ensure_ascii=False, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    plan = json.loads(PLAN.read_text(encoding="utf-8"))
    plan["livres"] = {
        "source": "QuestieDB Forever 1.1.14 + Wowhead Forever FR ; régénérer avec feuille-de-route/livres/build_livres.py",
        "pnj": pnj,
        "paliers": paliers,
        "livres": books,
    }
    PLAN.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    placed = sum(1 for b in books if b.get("map"))
    print(f"{len(books)} livres ({placed} placés), {len(paliers)} paliers, "
          f"{sum(len(p['recompenses']) for p in paliers)} récompenses.")


if __name__ == "__main__":
    main()
