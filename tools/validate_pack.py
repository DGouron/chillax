#!/usr/bin/env python3
"""Valide un pack JSON Chillax (ou feuille-de-route/plan.json) sans dépendance externe."""
import json
import sys
from pathlib import Path

VALID_FACTIONS = {"Alliance", "Horde", "Neutral"}


def validate_reward(reward, loc, errors):
    if not isinstance(reward, dict):
        errors.append(f"{loc}: récompense doit être un objet")
        return
    if not isinstance(reward.get("nom"), str) or not reward["nom"]:
        errors.append(f"{loc}: récompense sans nom")
    stats = reward.get("stats")
    if not isinstance(stats, dict):
        errors.append(f"{loc}: récompense sans table 'stats'")
    else:
        for k, v in stats.items():
            if not isinstance(v, (int, float)):
                errors.append(f"{loc}: stat '{k}' non numérique")


def validate_phase(phase, loc, seen_phases, seen_steps, errors):
    if not isinstance(phase, dict):
        errors.append(f"{loc}: phase doit être un objet")
        return
    pid = phase.get("id")
    if not isinstance(pid, str) or not pid:
        errors.append(f"{loc}: phase sans id")
    elif pid in seen_phases:
        errors.append(f"{loc}: id de phase en doublon '{pid}'")
    else:
        seen_phases.add(pid)
    if not isinstance(phase.get("title"), str) or not phase["title"]:
        errors.append(f"{loc} ({pid}): title manquant")
    faction = phase.get("faction")
    if faction is not None and faction not in VALID_FACTIONS:
        errors.append(f"{loc} ({pid}): faction invalide '{faction}'")
    steps = phase.get("steps")
    if not isinstance(steps, list):
        errors.append(f"{loc} ({pid}): steps doit être une liste")
        return
    for j, step in enumerate(steps):
        sloc = f"{loc}({pid}).steps[{j}]"
        if not isinstance(step, dict):
            errors.append(f"{sloc}: étape doit être un objet")
            continue
        sid = step.get("id")
        if not isinstance(sid, str) or not sid:
            errors.append(f"{sloc}: id manquant")
        elif sid in seen_steps:
            errors.append(f"{sloc}: id d'étape en doublon '{sid}'")
        else:
            seen_steps.add(sid)
        if not isinstance(step.get("label"), str) or not step["label"]:
            errors.append(f"{sloc} ({sid}): label manquant")
        for r_idx, reward in enumerate(step.get("recompenses") or []):
            validate_reward(reward, f"{sloc}.recompenses[{r_idx}]", errors)
    for r_idx, reward in enumerate(phase.get("recompenses") or []):
        validate_reward(reward, f"{loc}({pid}).recompenses[{r_idx}]", errors)


def validate_pack(path):
    data = json.loads(Path(path).read_text(encoding="utf-8"))
    errors = []
    if not isinstance(data.get("phases"), list):
        errors.append("phases doit être une liste")
    seen_phases, seen_steps = set(), set()
    for section in ("phases", "alternatives", "rapide"):
        for idx, phase in enumerate(data.get(section) or []):
            validate_phase(phase, f"{section}[{idx}]", seen_phases, seen_steps, errors)
    if "meta" in data:
        meta = data["meta"]
        if not isinstance(meta, dict) or meta.get("faction") not in VALID_FACTIONS:
            errors.append("meta.faction invalide")
    return data, errors


def main():
    targets = sys.argv[1:] or [str(Path(__file__).resolve().parent.parent / "feuille-de-route/plan.json")]
    failed = 0
    for target in targets:
        data, errors = validate_pack(target)
        if errors:
            failed += 1
            print(f"ÉCHEC {target} ({len(errors)} erreur(s)) :")
            for err in errors[:20]:
                print(f"  - {err}")
        else:
            print(
                f"OK {target} : {len(data.get('phases', []))} phases, "
                f"{len(data.get('alternatives', []))} alternatives, "
                f"{len(data.get('rapide', []))} rapides"
            )
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
