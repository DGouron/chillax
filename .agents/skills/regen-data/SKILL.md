---
name: regen-data
description: >-
  Regenerate derived data for Chillax from QuestieDB and Wowhead FR caches:
  the Ultra fast leveling route (rapide) and the library books dataset (livres).
  Use this skill when updating QuestieDB data, tweaking rapide/squelette.json,
  build_rapide.py, voyages.py, or build_livres.py.
---

# Regenerate QuestieDB & Wowhead Data

Rebuild the generated sections of `feuille-de-route/plan.json` from QuestieDB caches and Wowhead FR tooltips.

## Ultra fast route (`rapide`)

Source files in `feuille-de-route/rapide/`:
- `squelette.json`: zone order, level windows, and excluded quests.
- `build_rapide.py`: zone/location names and quest selection.
- `merge_rapide.py`: merges the generated route into `plan.json` (uses cache `rapide/qdb3.pickle`).
- `voyages.py`: travel steps (`voyage`) and flight masters (`plan.vols`).

Run from the repository root:
```sh
python3 -I feuille-de-route/rapide/build_rapide.py feuille-de-route/rapide/squelette.json /tmp/rapide.json
python3 -I feuille-de-route/rapide/merge_rapide.py . /tmp/rapide.json
python3 -I feuille-de-route/rapide/voyages.py .
python3 -I feuille-de-route/sync.py
```

## Library books (`livres`)

Source files in `feuille-de-route/livres/`:
- `build_livres.py`: extracts books, world objects, positions, tiers, and rewards from `rapide/qdb3.pickle` and Wowhead FR tooltips (cached in `wowhead-fr.json`).

Refresh `rapide/qdb3.pickle` first if QuestieDB was updated, then run:
```sh
python3 -I feuille-de-route/livres/build_livres.py
python3 -I feuille-de-route/sync.py
```

## Validation

Always finish by running:
```sh
tests/run-all.sh
```
Check `git diff --stat` and make sure no stray temporary files remain in the repository.
