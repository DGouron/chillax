# Chillax

Addon WoW Forever pour jouer en découverte : une route de leveling linéaire, des routes de métier rang par rang,
des découvertes en indices (pas en itinéraire) et une bourse qui ne vole rien à la forge. Une page compagnon
(« feuille de route ») affiche le même plan hors du jeu.

## Contenu

| Dossier | Rôle |
|---|---|
| `Chillax/` | L'addon. `Interface/AddOns/Chillax` du client Forever est un lien symbolique vers ce dossier. |
| `feuille-de-route/` | Source du plan (`plan.json`), synchro jeu ↔ page (`sync.py`), fusion de la recherche (`merge_research.py`), page HTML. |
| `tests/` | Banc Lua (fengari, API WoW simulées) et tests de la page (jsdom). |

## Boucle de travail

1. Modifier `feuille-de-route/plan.json` (ou le code dans `Chillax/`).
2. `python3 -I feuille-de-route/sync.py` : régénère `Chillax/Plan.lua`, `perso.json`, `plan-db.json`.
3. `tests/run-all.sh` (première fois : `npm install` dans `tests/`).
4. En jeu : `/reload` (un nouveau fichier ou un `.toc` modifié demande un redémarrage complet du client).

## Zones au choix

`plan.json` → `alternatives` : des phases complètes (même format que `phases`) avec `remplace` = l'id de la phase
du trajet dont elles peuvent prendre la place, sur le même créneau de niveaux, et `court` pour le libellé du bouton.
En jeu, le détail de la phase affiche un bouton par zone possible. Le choix vaut pour un seul perso
(`ChillaxDB.perso[clé].zones`), donc un reroll peut voir autre chose que le main.

## Repères Forever

- Interface 16001. QuestieDB Forever est déjà dans le cadre de cartes Forever ; quatre cartes diffèrent de Classic
  (Hurlevent, Carmines, Maleterres de l'Est, Mulgore).
- Plus de `GetSkillLineInfo` : uniquement `C_SkillInfo`.
