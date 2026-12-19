#!/usr/bin/env python3
"""Synchronise la feuille de route WoW Forever entre le jeu et la page.

Entrées :
  - plan.json : le plan (source unique, rédigé à la main)
  - SavedVariables de l'addon Chillax (instantané, cases cochées en jeu, journal /played)
  - SavedVariables de Questie (repli : quêtes terminées et journal d'événements)
  - export-page/etapes/*.json : cases cochées sur la page (export ArtifactData, facultatif)

Sorties :
  - ../Chillax/Plan.lua (AddOns/Chillax pointe ici) : plan + cases de la page, lus par le jeu au prochain /reload
  - perso.json, plan-db.json : documents pour la base de la page
  - etapes-vers-page.json : cases cochées en jeu à écrire dans la page

Usage : python3 -I sync.py [Nom du perso] [--no-sv] [--wow-dir CHEMIN] [--account COMPTE]
Variables d'environnement : WOW_FOREVER_DIR, WOW_ACCOUNT, WOW_CHAR.
"""
import argparse
import html
import json
import os
import re
import sys
import time
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

DEFAULT_WOW = Path.home() / "Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_"
HERE = Path(__file__).resolve().parent
# L'addon vit dans le dépôt (Interface/AddOns/Chillax est un lien vers lui) : écrire à côté du plan
# garde chaque copie de travail (worktree) indépendante du client.
ADDON_DIR = HERE.parent / "Chillax"
CACHE = HERE / "noms-quetes.json"
PAGE_EXPORT = HERE / "export-page/etapes"


def resolve_account_sv(wow_dir, account=None):
    """Trouve le dossier SavedVariables du compte sans coder de nom de compte en dur."""
    accounts_root = wow_dir / "WTF/Account"
    if account:
        return accounts_root / account / "SavedVariables"
    if not accounts_root.is_dir():
        return None
    candidates = [
        p for p in sorted(accounts_root.iterdir())
        if p.is_dir() and p.name != "SavedVariables" and (p / "SavedVariables").is_dir()
    ]
    return candidates[0] / "SavedVariables" if len(candidates) == 1 else None


# --- Lua -> Python -------------------------------------------------------------

def parse_lua_assignments(text):
    """Mini-parseur des fichiers SavedVariables (tables Lua sérialisées par le client)."""
    tokens = re.findall(
        r'--[^\n]*|"(?:\\.|[^"\\])*"|\[|\]|\{|\}|=|,|-?\d+\.?\d*(?:[eE][-+]?\d+)?|[A-Za-z_][A-Za-z0-9_]*',
        text,
    )
    tokens = [t for t in tokens if not t.startswith("--")]
    pos = 0

    def value():
        nonlocal pos
        tok = tokens[pos]
        pos += 1
        if tok == "{":
            return table()
        if tok.startswith('"'):
            return bytes(tok[1:-1], "utf-8").decode("unicode_escape").encode("latin-1").decode("utf-8")
        if tok in ("true", "false"):
            return tok == "true"
        if tok == "nil":
            return None
        return float(tok) if any(c in tok for c in ".eE") else int(tok)

    def table():
        nonlocal pos
        result, array = {}, []
        while tokens[pos] != "}":
            if tokens[pos] == "[":
                pos += 1
                key = value()
                pos += 2  # ] =
                result[key] = value()
            else:
                array.append(value())
            if tokens[pos] == ",":
                pos += 1
        pos += 1
        if array and not result:
            return array
        if not array and result and all(isinstance(k, int) for k in result):
            return [result[k] for k in sorted(result)]
        for i, item in enumerate(array, 1):
            result[i] = item
        return result

    assignments = {}
    while pos < len(tokens):
        name = tokens[pos]
        pos += 2  # nom =
        assignments[name] = value()
    return assignments


def load_sv(path):
    if not path.exists():
        return {}
    return parse_lua_assignments(path.read_text(encoding="utf-8"))


def clean_zone(zone):
    """Forever renvoie « Bois de la Pénombre (Duskwood) » : on garde le français."""
    return re.sub(r"\s*\([^()]*\)\s*$", "", zone) if isinstance(zone, str) else zone


def as_list(value):
    if value is None:
        return []
    if isinstance(value, dict):
        return [value[k] for k in sorted(value)]
    return value


# --- Python -> Lua ---------------------------------------------------------------

def to_lua(value, indent=0):
    pad = "  " * indent
    if value is None:
        return "nil"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return repr(value)
    if isinstance(value, str):
        escaped = value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
        return f'"{escaped}"'
    if isinstance(value, list):
        if not value:
            return "{}"
        inner = ",\n".join(f"{pad}  {to_lua(v, indent + 1)}" for v in value)
        return "{\n" + inner + f",\n{pad}}}"
    if isinstance(value, dict):
        if not value:
            return "{}"
        inner = ",\n".join(f"{pad}  [{to_lua(str(k))}] = {to_lua(v, indent + 1)}" for k, v in value.items())
        return "{\n" + inner + f",\n{pad}}}"
    raise TypeError(type(value))


# --- Utilitaires -------------------------------------------------------------------

def iso(epoch):
    return datetime.fromtimestamp(int(epoch), timezone.utc).isoformat()


def epoch(value):
    if isinstance(value, (int, float)):
        return int(value)
    if isinstance(value, str):
        return int(datetime.fromisoformat(value.replace("Z", "+00:00")).timestamp())
    return 0


def quest_names(ids):
    cache = json.loads(CACHE.read_text()) if CACHE.exists() else {}
    for qid in ids:
        if str(qid) in cache:
            continue
        url = f"https://nether.wowhead.com/forever/fr/tooltip/quest/{qid}"
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
            data = json.load(urllib.request.urlopen(req, timeout=20))
            tip = re.sub(r"<[^>]+>", " ", html.unescape(data.get("tooltip", "")))
            level = re.search(r"Level\s*(\d+)", tip)
            cache[str(qid)] = {"title": data.get("name"), "level": int(level.group(1)) if level else None}
        except Exception:
            cache[str(qid)] = {"title": None, "level": None}
        time.sleep(0.05)
    CACHE.write_text(json.dumps(cache, ensure_ascii=False, indent=1))
    return cache


# --- Cases cochées ------------------------------------------------------------------

CLASS_FR = {
    "PALADIN": "Paladin", "PRIEST": "Prêtre", "WARRIOR": "Guerrier", "MAGE": "Mage", "ROGUE": "Voleur",
    "HUNTER": "Chasseur", "WARLOCK": "Démoniste", "DRUID": "Druide", "SHAMAN": "Chaman",
}


def merge_steps(game_steps, page_steps):
    """La case la plus récente gagne. Renvoie l'état fusionné et ce qu'il faut écrire dans la page."""
    merged, to_page = {}, {}
    for step_id in set(game_steps) | set(page_steps):
        game, page = game_steps.get(step_id), page_steps.get(step_id)
        game_at = epoch(game.get("at")) if game else -1
        page_at = epoch(page.get("at")) if page else -1
        winner = game if game_at > page_at else page
        merged[step_id] = {"done": bool(winner.get("done")), "at": max(game_at, page_at)}
        if game_at > page_at:
            to_page[step_id] = {"done": bool(game.get("done")), "at": iso(game_at), "source": "jeu"}
    return merged, to_page


def page_steps():
    steps = {}
    if PAGE_EXPORT.exists():
        for path in PAGE_EXPORT.glob("*.json"):
            doc = json.loads(path.read_text())
            steps[path.stem] = doc.get("data", doc)
    return steps


# --- Programme ------------------------------------------------------------------------

def write_lua_plan(plan):
    """Écrit uniquement les données statiques du plan (aucune donnée personnelle dans Git)."""
    lua_plan = {k: plan.get(k) for k in ("phases", "alternatives", "rapide", "decouvertes", "talentOrder", "talentOrders", "talentClasse", "objectifs", "peche", "concours", "or", "gisements", "vols", "livres")}
    lua_plan = {k: v for k, v in lua_plan.items() if v is not None}
    (ADDON_DIR / "Plan.lua").write_text(
        "-- Généré par sync.py : ne pas modifier à la main.\n"
        f"Chillax_Plan = {to_lua(lua_plan)}\n",
        encoding="utf-8",
    )


def main():
    parser = argparse.ArgumentParser(description="Synchronise le plan Chillax et, en local, les SavedVariables.")
    parser.add_argument("char_pos", nargs="?", help="Nom du personnage (ex. « Aventurier » ou « Prénom Nom »).")
    parser.add_argument("--char", dest="char_opt", help="Nom du personnage (surcharge WOW_CHAR).")
    parser.add_argument("--wow-dir", default=os.environ.get("WOW_FOREVER_DIR", str(DEFAULT_WOW)),
                        help="Chemin vers World of Warcraft/_forever_ (env : WOW_FOREVER_DIR).")
    parser.add_argument("--account", default=os.environ.get("WOW_ACCOUNT"),
                        help="Nom du dossier de compte sous WTF/Account (env : WOW_ACCOUNT).")
    parser.add_argument("--no-sv", action="store_true",
                        help="Régénère uniquement Chillax/Plan.lua sans lire de SavedVariables.")
    args = parser.parse_args()

    plan = json.loads((HERE / "plan.json").read_text(encoding="utf-8"))
    write_lua_plan(plan)

    if args.no_sv:
        print(f"Plan.lua régénéré sans SavedVariables : {len(plan['phases'])} phases, "
              f"{len(plan['decouvertes'])} découvertes.")
        return

    account_sv = resolve_account_sv(Path(args.wow_dir), args.account)
    if not account_sv or not account_sv.is_dir():
        print("Aucun dossier SavedVariables trouvé (définir WOW_FOREVER_DIR / WOW_ACCOUNT ou utiliser --no-sv). "
              "Seul Chillax/Plan.lua a été régénéré.")
        return

    # Chillax ; repli sur l'ancien nom de l'addon (Feuille de route) si rien n'a encore été écrit.
    addon_db = load_sv(account_sv / "Chillax.lua").get("ChillaxDB") \
        or load_sv(account_sv / "FeuilleDeRoute.lua").get("FeuilleDeRouteDB") or {}
    chars = addon_db.get("chars") or {k: v for k, v in addon_db.items() if isinstance(v, dict) and "quests" in v}

    who = args.char_opt or args.char_pos or os.environ.get("WOW_CHAR") or plan.get("perso")
    if not who and chars:
        best = max(chars, key=lambda k: chars[k].get("updatedAt", 0) if isinstance(chars[k], dict) else 0)
        who = chars[best].get("name") or best.split("-")[0]
    if not who:
        print("Aucun personnage indiqué ni trouvé dans SavedVariables (passer --char ou WOW_CHAR). "
              "Seul Chillax/Plan.lua a été régénéré.")
        return

    questie = load_sv(account_sv / "Questie.lua").get("QuestieConfig", {}).get("char", {}).get(who, {})
    # En jeu, UnitName peut renvoyer le prénom seul : on garde l'instantané le plus récent.
    names = {who, who.split()[0]}
    candidates = [k for k, v in chars.items() if isinstance(v, dict) and (v.get("name") in names or k.split("-")[0] in names)]
    char_key = max(candidates, key=lambda k: (bool(as_list(chars[k].get("skills"))), chars[k].get("updatedAt", 0)), default=None)
    addon = chars.get(char_key) if char_key else None
    class_id = addon.get("class") if addon else None
    journal_played = as_list((addon_db.get("journal") or {}).get(char_key)) if char_key else []

    # Événements Questie : quêtes acceptées/rendues et montées de niveau (heure réelle).
    journey = as_list(questie.get("journey"))
    completed = sorted(as_list(addon["completed"]) if addon else [int(q) for q in (questie.get("complete") or {})])
    done = set(completed)
    last_state, levels = {}, []
    for event in journey:
        if event.get("Event") == "Quest":
            last_state[int(event["Quest"])] = event
        elif event.get("Event") == "Level":
            levels.append({"level": int(event["NewLevel"]), "at": iso(event["Timestamp"])})
    recent = sorted((e for e in last_state.values() if e["SubType"] == "Complete"),
                    key=lambda e: -int(e["Timestamp"]))[:15]

    if addon:
        quests = [
            {
                "id": q["id"], "title": q.get("title"), "level": q.get("level"),
                "requiredLevel": q.get("requiredLevel"), "zone": clean_zone(q.get("zone")), "finisher": clean_zone(q.get("finisher")),
                "complete": bool(q.get("complete")),
                "objectives": [{"text": o.get("text"), "done": bool(o.get("done"))} for o in as_list(q.get("objectives"))],
            }
            for q in as_list(addon.get("quests"))
        ]
    else:
        quests = [
            {"id": q, "title": None, "level": None, "zone": None, "complete": False, "objectives": []}
            for q, e in last_state.items() if e["SubType"] == "Accept" and q not in done
        ]

    names = quest_names([q["id"] for q in quests] + [int(e["Quest"]) for e in recent])
    for q in quests:
        cached = names.get(str(q["id"]), {})
        q["title"] = q["title"] or cached.get("title") or f"Quête {q['id']}"
        q["level"] = q["level"] or cached.get("level")

    played = addon.get("played") if addon else None
    updated = addon["updatedAt"] if addon else max((int(e["Timestamp"]) for e in journey), default=int(time.time()))
    perso = {
        "name": who, "classe": CLASS_FR.get(class_id, "Paladin"), "spe": "Protection" if class_id in (None, "PALADIN") else None,
        "source": "addon" if addon else "questie",
        "updatedAt": iso(updated),
        "level": addon["level"] if addon else (levels[-1]["level"] if levels else None),
        "xp": addon.get("xp") if addon else None,
        "xpMax": addon.get("xpMax") if addon else None,
        "rested": addon.get("rested") if addon else None,
        "zone": clean_zone(addon.get("zone")) if addon else None,
        "subzone": clean_zone(addon.get("subzone")) if addon else None,
        "money": addon.get("money") if addon else None,
        "talentPointsUnspent": addon.get("talentPointsUnspent") if addon else None,
        "skills": list({s["name"]: {"name": s["name"], "rank": s["rank"], "max": s["max"]} for s in reversed(as_list(addon.get("skills")))}.values())[::-1] if addon else [],
        "played": {"total": played["total"], "level": played["level"], "at": iso(played["at"])} if played else None,
        "journal": [{"level": j["level"], "played": j["played"], "at": iso(j["at"]), "zone": clean_zone(j.get("zone"))} for j in journal_played],
        "levels": levels,
        "available": [
            {"id": a["id"], "name": a.get("name"), "level": a.get("level"), "zone": clean_zone(a.get("zone"))}
            for a in as_list(addon.get("available"))
        ] if addon else [],
        "completedCount": len(completed),
        "completed": completed,
        "quests": quests,
        "recent": [
            {"id": int(e["Quest"]), "title": names.get(str(e["Quest"]), {}).get("title") or f"Quête {e['Quest']}",
             "playerLevel": int(e["Level"]), "at": iso(e["Timestamp"])}
            for e in recent
        ],
    }

    # Cases cochées en jeu : celles du perso lu (format profils), sinon l'ancien format commun au compte.
    game_steps = {}
    char_name = char_key.split("-")[0] if char_key else None
    sources = [v.get("etapes") for k, v in (addon_db.get("perso") or {}).items()
               if isinstance(v, dict) and k.split("-")[0] == char_name] or [addon_db.get("etapes")]
    for source in sources:
        for step_id, state in (source or {}).items():
            if isinstance(state, dict) and epoch(state.get("at")) >= epoch((game_steps.get(step_id) or {}).get("at")):
                game_steps[step_id] = state
    merged, to_page = merge_steps(game_steps, page_steps())
    (HERE / "perso.json").write_text(json.dumps(perso, ensure_ascii=False, indent=1), encoding="utf-8")
    # La page suit un seul perso : on retire les phases et objectifs écrits pour une autre classe.
    page_plan = dict(plan)
    if class_id:
        for key in ("phases", "alternatives", "objectifs"):
            page_plan[key] = [item for item in plan.get(key, []) if item.get("classe") in (None, class_id)]
    (HERE / "plan-db.json").write_text(json.dumps({**page_plan, "updatedAt": iso(time.time())}, ensure_ascii=False, indent=1), encoding="utf-8")
    (HERE / "etapes-vers-page.json").write_text(json.dumps(to_page, ensure_ascii=False, indent=1), encoding="utf-8")

    print(f"{who} : niveau {perso['level']}, {len(quests)} quêtes en cours, {len(completed)} terminées "
          f"(source {perso['source']}).")
    print(f"Cases : {len(merged)} fusionnées, {len(to_page)} à envoyer vers la page. "
          f"Plan : {len(plan['phases'])} phases, {len(plan['decouvertes'])} découvertes.")


if __name__ == "__main__":
    main()
