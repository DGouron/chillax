---
name: verify-chillax
description: >-
  Run and diagnose the full Chillax test suite (Lua 5.1 syntax check, fengari
  harness in test and real modes, and jsdom companion-page tests). Use this
  skill after modifying any file in Chillax/, feuille-de-route/, or tests/, or
  when the user asks to verify or test the addon.
---

# Verify Chillax

Execute the full verification pipeline for the Chillax addon and its companion page.

## Steps

1. If `tests/node_modules/` is missing, install dependencies first:
   ```sh
   cd tests && npm install
   ```
2. Run the full suite from the repository root:
   ```sh
   tests/run-all.sh
   ```
   This runs, in order:
   - `node check-syntax.js` — validates Lua 5.1 syntax for every `*.lua` file in `Chillax/` via `luaparse`.
   - `node run.js test` — runs `tests/harness.lua` in `test` mode (expects no `ÉCHEC` and `Harness terminé sans erreur`).
   - `node run.js real` — runs `tests/harness.lua` in `real` mode (expects `Erreurs : 0`).
   - `node page/test.js`, `node page/test-reel.js`, `node page/route-check.js` — validates `feuille-de-route/feuille-de-route.html` under `jsdom` (expects `erreurs: 0`).

## Running Targeted Checks

- Syntax only: `node tests/check-syntax.js`
- Lua harness only: `node tests/run.js test` or `node tests/run.js real`
- Single page check: `node tests/page/test.js`

## Common Failures

- **Missing `plan-db.json` or `perso.json`** in jsdom tests: these files are generated and gitignored. Run `python3 -I feuille-de-route/sync.py` first.
- **Lua syntax error**: verify the code uses Lua 5.1 syntax only (`luaparse` enforces `luaVersion: "5.1"`).
- **Real-mode harness error**: check whether `Chillax/Plan.lua` is out of sync with `feuille-de-route/plan.json` after editing the plan.
