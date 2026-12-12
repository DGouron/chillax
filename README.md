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
du trajet dont elles peuvent prendre la place, ou une liste d'ids, et `court` pour le libellé du bouton.
Avec une liste, l'alternative prend la place de la première phase et les autres sortent de la route
(Sombrivage remplace d'un coup le quartier des Nains, Comté-du-Lac, le retour à la Colline, le SI:7 et la fin de la
Marche de l'Ouest). `retire` liste ce qui devient impossible ailleurs sans les phases remplacées : des ids d'étape
(la suite défias aux Carmines) ou des ids de quête (une quête seule sort de son étape).
En jeu, le détail de la phase affiche un bouton par zone possible ; sur une zone qui en remplace plusieurs,
« Route du plan » les rend toutes. Le choix vaut pour un seul perso (`ChillaxDB.perso[clé].zones`), donc un reroll
peut voir autre chose que le main.

## Routes de métier et sac

- `plan.json` → `objectifs` : une route par métier (Minage, Forge, Pêche, Couture, Enchantement…), affichée
  seulement pour un perso qui a appris le métier. Paliers `formation` (`max`, `requis`, `level`), `artisanat`
  (tranche `de`/`a` + `recette`) et `objet` (coché à la main : plans, bâtonnets runiques).
- Les composants d'une recette se comptent par nom (normalisé) : sacs, compteurs « 3 / 5 » et onglet Sac.
  Un brut compte pour ce qu'il donne : minerai → barre (1 pour 1), étoffe → rouleau (lin 2, laine 3, soie 4,
  tisse-mage et runique 5). `recette.stock` (rouleaux cousus d'avance) ne s'ajoute pas aux besoins, que les étapes
  suivantes réclament déjà.
- Onglet Sac : la forge garde le minerai, la couture le tissu, l'enchantement les verts (« À désenchanter » tant que
  l'Enchantement n'est pas à 300 et que le rang suffit pour le niveau d'objet, seuils de Classic).
- Recettes Couture/Enchantement : noms et composants tirés des tooltips Wowhead Forever FR (correctifs compris).

## Étapes de métier, de classe et donjons

- `metier` sur une étape (`"Minage"`, `"Couture"`…) : affichée seulement si le perso a appris ce métier, sinon
  masquée et non comptée. `classe` sur une étape : idem pour une classe.
- Les donjons (`cote: "groupe"`) restent hors du trajet. Chillax indique leur moment idéal : l'étape encore à faire
  qui couvre le milieu de leur tranche, de préférence sur une carte commune (les Mortemines pendant la Marche de
  l'Ouest). La route le note sur l'étape (« donjon : … ») et sur le donjon (« idéal à l'étape N »).

## Repères Forever

- Interface 16001. QuestieDB Forever est déjà dans le cadre de cartes Forever ; quatre cartes diffèrent de Classic
  (Hurlevent, Carmines, Maleterres de l'Est, Mulgore).
- Plus de `GetSkillLineInfo` : uniquement `C_SkillInfo`.
