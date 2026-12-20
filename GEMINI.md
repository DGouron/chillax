# Chillax — Instructions Gemini / Antigravity

Addon **World of Warcraft Forever** (`Interface: 16001`) en Lua 5.1 pour jouer en découverte : route de leveling linéaire, mode **Ultra fast** pour les rerolls, guidage en jeu, routes de métier, livres de bibliothèque, quêtes chronométrées, et page compagnon « feuille de route » (`feuille-de-route/feuille-de-route.html`).

## Architecture du dépôt

| Chemin | Rôle |
|---|---|
| `Chillax/` | Code de l'addon (`Interface/AddOns/Chillax` du client Forever est un lien symbolique vers ce dossier). |
| `Chillax/Chillax.toc` | Manifeste et ordre de chargement : `Plan.lua`, `Core/` (`Events`, `Store`), `Locale/` (`enUS`, `frFR`), `Adapters/` (`QuestieAdapter`, `WaypointAdapter`, `MapPinsAdapter`), `Domain/` (`PackRegistry`, `GearAdvisor`, `Equipment`, `Talents`, `Character`, `Route`, `Professions`, `Bags`, `Context`, `Farm`, `Snapshot`, `Journal`, `Profil`, `Livres`, `Chrono`, `GuideEngine`, `Director`), `Sync/` (`ImportExport`), `UI/` (`Theme`, `Widgets`, `Shell`, `Views/*`, `GuideHUD`). |
| `data/` | Schéma canonique `schemas/pack.schema.json` et profils de poids d'équipement (`specs/`). |
| `tools/` | Validateur de packs JSON (`validate_pack.py`). |
| `web/` | Companion Web statique autonome (Vite + React + TypeScript), déployé sur GitHub Pages (`CHILLAX1:` + drag & drop `Chillax.lua`). |
| `.pkgmeta` | Configuration `BigWigsMods/packager` (releases CurseForge / Wago / GitHub sur tag `v*`). |
| `Chillax/Plan.lua` | **Fichier généré** par `feuille-de-route/sync.py`. Ne jamais l'éditer à la main. |
| `feuille-de-route/plan.json` | **Source unique** du plan (`phases`, `alternatives`, `rapide`, `objectifs`, `livres`, etc.). |
| `feuille-de-route/sync.py` | Synchronise `plan.json` et les `SavedVariables` vers `Chillax/Plan.lua`, `perso.json`, `plan-db.json` et `etapes-vers-page.json`. |
| `feuille-de-route/rapide/` | Générateurs de la route Ultra fast (`build_rapide.py`, `merge_rapide.py`, `voyages.py`, `squelette.json`, cache `qdb3.pickle`). |
| `feuille-de-route/livres/` | Générateur des livres de bibliothèque (`build_livres.py`, cache `wowhead-fr.json`). |
| `tests/` | Vérification syntaxique Lua 5.1 (`check-syntax.js`), banc Lua fengari (`run.js test\|real` + `harness.lua`), tests jsdom de la page (`page/*.js`). |

## Règles impératives

1. **Ne jamais éditer `Chillax/Plan.lua` directement.** Modifier `feuille-de-route/plan.json`, puis lancer `python3 -I feuille-de-route/sync.py`.
2. **Ne pas toucher à `.claude/`** : il s'agit uniquement de copies de travail locales (`worktrees`) ignorées par Git.
3. **Compatibilité Lua 5.1 & WoW Forever (`Interface: 16001`)** :
   - Vérifiée par `luaparse` en mode Lua 5.1 (pas de `goto`, pas d'opérateurs bit à bit Lua 5.3, etc.).
   - Utiliser `C_SkillInfo` (plus de `GetSkillLineInfo`).
   - Quêtes chronométrées : `C_QuestLog.GetQuestTimers` (renvoie `{ questID, questTimer }`) et `C_QuestLog.IsFailed`.
   - Quatre cartes diffèrent de Classic (Hurlevent, Carmines, Maleterres de l'Est, Mulgore) ; QuestieDB Forever est déjà dans ce repère.
   - Ne jamais manipuler `Questie_BaseFrame` en combat.
4. **Ne pas inventer de fichiers générés ignorés par Git** (`perso.json`, `plan-db.json`, `etapes-vers-page.json`, `export-page/`, `plan.avant-*.json`).
5. **Toujours valider avant de terminer** : exécuter `tests/run-all.sh` dès que `Chillax/`, `feuille-de-route/plan.json`, `feuille-de-route/feuille-de-route.html` ou `tests/` est modifié.
6. **Rechargement en jeu** : rappeler à l'utilisateur que `/reload` suffit pour une modification Lua, mais qu'un nouveau fichier ou un changement dans `Chillax/Chillax.toc` demande un redémarrage complet du client.

## Conventions

- **Langue** : interface en jeu, commentaires, documentation et réponses en français.
- **Commits** : messages courts en anglais avec préfixe conventionnel (`feat:`, `fix:`, `test:`), comme dans l'historique Git.
- **Tests** : lorsqu'une nouvelle logique de jeu est ajoutée dans `Chillax/`, couvrir le cas dans `tests/harness.lua`.
- **Documentation** : les détails fonctionnels complets (zones au choix, Ultra fast, guidage, grottes, trajets, chronos, métiers, livres) sont dans `README.md`.

## Skills du projet (`.agents/skills/`)

- `verify-chillax` : lancer et diagnostiquer la suite complète de tests (`tests/run-all.sh`).
- `sync-plan` : modifier `feuille-de-route/plan.json` et régénérer `Chillax/Plan.lua` et les JSON dérivés.
- `regen-data` : régénérer les données Ultra fast ou les livres de bibliothèque depuis QuestieDB / Wowhead FR.
