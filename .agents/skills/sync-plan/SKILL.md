---
name: sync-plan
description: >-
  Edit feuille-de-route/plan.json and regenerate Chillax/Plan.lua, perso.json,
  plan-db.json, and etapes-vers-page.json via sync.py. Use this skill whenever
  changing routes, steps, alternative zones, Ultra fast hubs, professions, or
  library books in the plan.
---

# Sync Plan

Update the single source of truth (`feuille-de-route/plan.json`) and regenerate all derived addon and companion-page files.

## Rules

- **Never** edit `Chillax/Plan.lua` directly — it is overwritten by `sync.py`.
- Keep changes minimal and strictly scoped to the requested section of `feuille-de-route/plan.json` (`phases`, `alternatives`, `rapide`, `objectifs`, `livres`, etc.).

## Steps

1. Edit `feuille-de-route/plan.json` as needed.
   - Check `README.md` for field semantics (`remplace`, `retire`, `court`, `marge`, `bonus`, `niveaux`, `requis`, `voyage`, `cote: "groupe"`, `metier`, `classe`, etc.).
2. Regenerate derived files from the repository root:
   ```sh
   python3 -I feuille-de-route/sync.py
   ```
   Optional: pass a character name as argument (`python3 -I feuille-de-route/sync.py "Nom du perso"`).
   > Note: `sync.py` reads WoW `SavedVariables` from `~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/WTF/Account/.../SavedVariables` if present.
3. Verify everything stays consistent by running:
   ```sh
   tests/run-all.sh
   ```
4. Check `git status` and `git diff --stat`:
   - `Chillax/Plan.lua` and `feuille-de-route/plan.json` are tracked.
   - `perso.json`, `plan-db.json`, `etapes-vers-page.json`, `export-page/`, and `plan.avant-*.json` are gitignored.
5. Remind the user to run `/reload` in game to pick up the updated `Plan.lua`.
