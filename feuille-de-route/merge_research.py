"""Fusionne la recherche (research/*.json) dans plan.json, la source unique du plan.

- research/positions.json : titre d'accroche + position (map, x, y, npc) des découvertes, coins de pêche, concours.
- research/routes-metiers.json : route rang par rang de chaque métier, lieux des paliers de monture.

Les ids existants sont conservés : les cases déjà cochées (obj-<id>, dec-<id>) restent valables.
Usage : python3 -I merge_research.py [--dry-run]
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
PLAN = ROOT / "plan.json"
POSITIONS = ROOT / "research" / "positions.json"
ROUTES = ROOT / "research" / "routes-metiers.json"

PLACE_KEYS = ("zone", "map", "x", "y", "npc", "nom", "note")
STEP_KEYS = ("id", "type", "label", "detail", "zone", "de", "a", "max", "rang", "requis", "level", "gold",
             "recette", "ou", "forever", "icon", "niveau")


def number(value):
    if isinstance(value, bool) or value is None:
        return None
    if isinstance(value, (int, float)):
        return value
    try:
        text = str(value).replace(",", ".").strip()
        return float(text) if "." in text else int(text)
    except ValueError:
        return None


def clean_place(place):
    out = {}
    for key in PLACE_KEYS:
        value = place.get(key)
        if key in ("map", "npc"):
            value = number(value)
            value = int(value) if value else None
        elif key in ("x", "y"):
            value = number(value)
            value = round(float(value), 1) if value is not None else None
        if value not in (None, ""):
            out[key] = value
    has_position = "npc" in out or ("map" in out and "x" in out and "y" in out)
    return out if has_position or out.get("zone") else None


def clean_step(step):
    out = {}
    for key in STEP_KEYS:
        value = step.get(key)
        if value in (None, "", []):
            continue
        if key in ("de", "a", "max", "rang", "requis", "level", "niveau"):
            value = number(value)
            if value is None:
                continue
            value = int(value)
        elif key == "gold":
            value = number(value)
            if not value:
                continue
        elif key == "ou":
            value = [p for p in (clean_place(p) for p in value if isinstance(p, dict)) if p]
            if not value:
                continue
        elif key == "recette":
            if not isinstance(value, dict) or not value.get("nom"):
                continue
            compos = [{"nom": c.get("nom"), "qte": int(number(c.get("qte")) or 1)}
                      for c in value.get("compos") or [] if isinstance(c, dict) and c.get("nom")]
            value = {"nom": value["nom"], "compos": compos, **({"fois": int(number(value["fois"]))}
                                                                  if number(value.get("fois")) else {})}
        out[key] = value
    return out


def merge_positions(plan, positions):
    targets = {d["id"]: d for d in plan.get("decouvertes", [])}
    targets.update({s["id"]: s for s in plan.get("peche", [])})
    if plan.get("concours"):
        targets["concours"] = plan["concours"]
    applied, missing = 0, []
    for entry in positions:
        target = targets.get(entry.get("id"))
        if target is None:
            missing.append(entry.get("id"))
            continue
        if entry.get("titre"):
            target["titre"] = entry["titre"]
        place = clean_place(entry)
        if place:
            for key in ("map", "x", "y", "npc"):
                if key in place:
                    target[key] = place[key]
        if entry.get("precision"):
            target["precision"] = entry["precision"]
        if entry.get("source"):
            target["sourcePosition"] = entry["source"]
        applied += 1
    without = [key for key, value in targets.items() if "map" not in value and "npc" not in value]
    return applied, missing, without


def merge_routes(plan, routes):
    report = []
    objectifs = {o["id"]: o for o in plan.get("objectifs", [])}
    for metier in ("minage", "forge", "peche", "cuisine", "secourisme"):
        steps = routes.get(metier)
        objectif = objectifs.get(metier)
        if not steps or objectif is None:
            continue
        new = [clean_step(s) for s in steps if isinstance(s, dict) and s.get("id") and s.get("label")]
        old_ids = [p["id"] for p in objectif.get("paliers", [])]
        new_ids = {s["id"] for s in new}
        lost = [i for i in old_ids if i not in new_ids]
        # Un palier oublié par la recherche est gardé tel quel, à la fin : jamais de case perdue.
        for palier in objectif.get("paliers", []):
            if palier["id"] in lost:
                new.append(palier)
        objectif["paliers"] = new
        report.append(f"{metier} : {len(new)} étapes ({len(lost)} ancien(s) gardé(s) : {', '.join(lost) or '-'})")
    monture = objectifs.get("monture")
    places = routes.get("monture_ou") or {}
    if monture:
        count = 0
        for palier in monture.get("paliers", []):
            ou = [p for p in (clean_place(p) for p in places.get(palier["id"], []) if isinstance(p, dict)) if p]
            if ou:
                palier["ou"] = ou
                count += 1
        report.append(f"monture : {count} palier(s) localisé(s)")
    return report


def main():
    dry = "--dry-run" in sys.argv
    plan = json.loads(PLAN.read_text(encoding="utf-8"))
    if POSITIONS.exists():
        applied, missing, without = merge_positions(plan, json.loads(POSITIONS.read_text(encoding="utf-8")))
        print(f"Positions : {applied} appliquées ; ids inconnus : {missing or '-'} ; encore sans position : {without or '-'}")
    else:
        print("Positions : research/positions.json absent.")
    if ROUTES.exists():
        for line in merge_routes(plan, json.loads(ROUTES.read_text(encoding="utf-8"))):
            print("Routes", line)
    else:
        print("Routes : research/routes-metiers.json absent.")
    if dry:
        print("(essai : plan.json non modifié)")
        return
    backup = ROOT / "plan.avant-recherche.json"
    if not backup.exists():
        backup.write_text(PLAN.read_text(encoding="utf-8"), encoding="utf-8")
    PLAN.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("plan.json mis à jour (sauvegarde : plan.avant-recherche.json).")


if __name__ == "__main__":
    main()
