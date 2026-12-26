# Chillax

**Feuille de route tranquille pour World of Warcraft Forever** — un addon modulaire en Lua 5.1 accompagné d’une application web 100 % locale pour jouer en découverte (ou foncer en mode *Ultra fast* avec ses rerolls).

[![Companion Web](https://img.shields.io/badge/Companion_Web-dgouron.github.io%2Fchillax-e2b657?style=for-the-badge)](https://dgouron.github.io/chillax/)
[![CI](https://github.com/DGouron/chillax/actions/workflows/ci.yml/badge.svg)](https://github.com/DGouron/chillax/actions/workflows/ci.yml)
[![Pages](https://github.com/DGouron/chillax/actions/workflows/pages.yml/badge.svg)](https://github.com/DGouron/chillax/actions/workflows/pages.yml)
![WoW Forever](https://img.shields.io/badge/WoW_Forever-Interface_16001-7fb0e6)
![Lua](https://img.shields.io/badge/Lua-5.1-7fb0e6)
![Langues](https://img.shields.io/badge/Langues-FR_%7C_EN-6cc28a)

**Site en ligne :** https://dgouron.github.io/chillax/ · [Télécharger / Releases](https://github.com/DGouron/chillax/releases) · [Signaler un bug](https://github.com/DGouron/chillax/issues)

---

## Ce que propose Chillax

| Fonction | En bref |
|---|---|
| **Route de leveling** | Parcours linéaire Alliance (1–60) avec **zones alternatives** par personnage, **Ultra fast** (23 zones, ~800 quêtes solo, hubs enchaînés par le plus court chemin sans sauter de niveau) et **équipement conseillé** par classe/spé (Paladin & Prêtre). |
| **Guidage en jeu** | Flèche directionnelle vers le prochain geste (*prendre / faire / rendre*), apprentissage automatique des entrées de grottes et des passages inter-cartes, suivi des **trajets** (vol, bateau, pied), et **boutons des objets de quête à utiliser** contre le cadre (le suivi Questie étant caché). **Tournée sur la carte** : les prochains gestes numérotés sur la carte du monde (reliés dans l’ordre par un **trait continu** qui suit les routes et ta position ; routes, lacs et montagnes relevés sur les cartes du jeu dans 23 zones, **cols appris** quand tu les franchis) et la minicarte, où le même trait part de toi ; **ordre des objectifs planifié** pour marcher le moins possible ; **circuit de chasse** (un camp vidé et quitté n’est plus visé), objectifs **en chemin** signalés, quêtes du **hub suivant** prises en passant. |
| **Quêtes chronométrées** | Alertes à l’acceptation et aux paliers (5 min, 2 min, 1 min, 30 s), priorité automatique dans le guidage, détours intelligents si le chrono tient. |
| **Métiers & Sac** | Routes rang par rang (Minage, Forge, Couture, Enchantement, Pêche…) et tri automatique des sacs par **Item ID** (*garder / désenchanter / HV / marchand*), indépendant de la langue du client. |
| **Talents** | Onglet *Talents* : l’**arbre réel de Forever** lu en jeu (C_Traits), dessiné en trois arbres, avec la **vision au niveau 60**, l’ordre des points et le **pourquoi** de chaque choix. Bandeau « point à dépenser » basé sur tes rangs réels (Maj-clic : onglet). |
| **Livres de bibliothèque** | Suivi des 40 livres, paliers 10 / 20 / 25 / 35 avec récompense conseillée selon ta classe, repères sur la minicarte et annonces de zone. |
| **Découvertes** | Carnet d’indices sans spoiler (bouton *Révéler* uniquement si tu bloques). |
| **Multi-perso & Rythme** | Profils `route` / `mule`, progression indépendante par reroll, historique `/played` et XP/h. |
| **Companion Web** | Même plan hors du jeu, **sans serveur** : import par chaîne `CHILLAX1:` ou glisser-déposer local de `Chillax.lua`. |

---

## Installation (joueurs)

1. Copie (ou crée un lien symbolique vers) le dossier `Chillax/` dans :
   ```text
   World of Warcraft/_forever_/Interface/AddOns/Chillax
   ```
2. Dépendances **optionnelles** recommandées :
   - **Questie** — positions des PNJ/objectifs, XP mesurée, quêtes disponibles et suivi.
   - **TomTom** — flèche supplémentaire et `HereBeDragons-Pins` (repères de livres).
   - **Auctionator** — estimation de prix HV dans l’onglet *Sac*.
3. Lance le jeu (ou `/reload` après une simple mise à jour Lua ; un **redémarrage complet** est nécessaire si `Chillax.toc` change).

---

## Commandes en jeu

| Commande | Action |
|---|---|
| `/chill` *(ou `/chillax`, `/fdr`)* | Ouvre / ferme le panneau |
| `/chill rapide [niveau\|off]` | Active / règle le mode **Ultra fast** (ex. `/chill rapide 40`, `/chill rapide off`) |
| `/chill guide [on\|off\|questie\|carte]` | Active/coupe la flèche de guidage, l’affichage du suivi Questie ou la tournée sur la carte |
| `/chill spe <nom>` | Définit la spé d’équipement (`prot`, `vindicte`, `sacre`, `ombre`, `disc`) |
| `/chill sac` · `/chill livres` | Ouvre directement l’onglet *Sac* ou *Livres* |
| `/chill profil <route\|mule>` | Choisit le profil du personnage |
| `/chill export` · `/chill import` | Génère ou colle une chaîne `CHILLAX1:` pour synchroniser avec le web |
| `/chill rappels` | Active / coupe les rappels de passage en chat |
| `/chill bonus [on\|off]` | Bonus actifs (Onyxia, repas, sac de couchage), heures où Onyxia tombe, monstres d’abord sous un grand buff ; active / coupe les conseils |
| `/chill duvet` | Guide vers la chaîne cachée du sac de couchage (Alliance, niveau 14) ; à nouveau pour reprendre la route |
| `/chill detour` | Coupe / remet les propositions de détour au bas du cadre (clic : y aller ; clic droit : écarter, ou reprendre la route) |
| `/chill talent` · `/chill talent debug` | Réaffiche le bandeau du prochain talent ; diagnostic de l’arbre lu en jeu |
| `/chill debug` · `/chill reset` | Affiche les erreurs protégées ou remet la fenêtre au centre |

---

## Synchronisation jeu ↔ Companion Web

Aucune donnée personnelle n’est envoyée à un serveur : tout reste dans ton navigateur (`localStorage`).

```mermaid
flowchart LR
    WoW["Chillax en jeu"] -->|"/chill export (CHILLAX1:...)"| Web["Companion Web (GitHub Pages)"]
    SV["Chillax.lua (SavedVariables)"] -->|"Glisser-déposer local"| Web
    Web -->|"Chaîne CHILLAX1: retour"| WoW2["/chill import"]
```

---

## Architecture

```mermaid
flowchart TB
    UI["UI/ — Theme, Widgets, Shell (RegisterTab), Commands, Views/*, GuideHUD"]
    Sync["Sync/ — ImportExport (CHILLAX1 Base64 + JSON)"]
    Domain["Domain/ — Route, GuideEngine, GearAdvisor, Bags, Livres, Chrono, Talents, PackRegistry"]
    Adapters["Adapters/ — QuestieAdapter, WaypointAdapter, MapPinsAdapter"]
    Core["Core/ & Locale/ — Events, Store (ChillaxDB), enUS, frFR"]
    Data["data/ & feuille-de-route/plan.json — Source unique validée"]

    UI --> Domain
    UI --> Sync
    Sync --> Core
    Domain --> Core
    Domain --> Adapters
    Data -.->|"sync.py → Plan.lua & web/"| Domain
```

| Dossier | Rôle |
|---|---|
| `Chillax/` | Addon WoW (`Core/`, `Locale/`, `Adapters/`, `Domain/`, `Sync/`, `UI/`, `Plan.lua` généré). |
| `feuille-de-route/` | Source unique du plan (`plan.json`), script `sync.py` et générateurs QuestieDB / Wowhead FR. |
| `data/` | Schéma JSON canonique (`schemas/pack.schema.json`) et poids de stats par classe/spé (`specs/`). |
| `tools/` | Validateur de packs JSON (`validate_pack.py`) et règles d’architecture de l’addon (`check_architecture.py`). |
| `web/` | Companion Web **Vite + React + TypeScript**, déployé automatiquement sur GitHub Pages. |
| `tests/` | Syntaxe Lua 5.1 (`luaparse`), banc Lua (`fengari`, `specs/` par domaine), tests de mutation (`mutation/`) et fixtures CI ; tests unitaires Vitest dans `web/`. |

---

## Développement local

### Prérequis & tests

```sh
# 1. Installer les dépendances de test (une seule fois)
cd tests && npm install && cd ..

# 2. Régénérer Chillax/Plan.lua sans lire de SavedVariables
python3 -I feuille-de-route/sync.py --no-sv

# 3. Valider le plan JSON et lancer toute la suite de tests
python3 -I tools/validate_pack.py feuille-de-route/plan.json tests/fixtures/plan-db.json
python3 -I tools/check_architecture.py
tests/run-all.sh
```

#### Que vaut une vérification ? Les tests de mutation

`tests/mutation/run.js` glisse de petites fautes dans des copies de l’addon (`<` au lieu de `<=`, `and` au lieu de `or`, un retour supprimé…) et relance le banc à chaque fois. Une faute qui laisse le banc vert est un comportement que rien ne protège : elle est listée avec son fichier et sa ligne.

```sh
sudo apt install lua5.1                                  # ou : pip install lupa
node tests/mutation/run.js Domain/Route.lua              # tout un fichier
node tests/mutation/run.js --sample 80 Domain/Bags.lua   # 80 fautes tirées au sort, toujours les mêmes
node tests/mutation/run.js --changed origin/main         # seulement les lignes que ta branche modifie
```

Les tests qui en sortent vivent dans `tests/specs/`, un fichier par domaine, lancés par `tests/harness.lua`. Une faute qui ne change aucun comportement va dans `tests/mutation/equivalents.json`, avec sa raison.

### Lancer le Companion Web en local

```sh
cd web
npm install
npm run dev      # synchronise automatiquement plan.json et specs.json
```

<details>
<summary><strong>Régénérer les données depuis QuestieDB / Wowhead FR</strong></summary>

Les scripts lisent le client WoW via la variable d’environnement `WOW_FOREVER_DIR` (et `WOW_ACCOUNT` / `WOW_CHAR` pour `sync.py`).

```sh
export WOW_FOREVER_DIR="/chemin/vers/World of Warcraft/_forever_"

# Route Ultra fast (zones et exclusions dans feuille-de-route/rapide/squelette.json)
python3 -I feuille-de-route/rapide/build_rapide.py feuille-de-route/rapide/squelette.json /tmp/rapide.json
python3 -I feuille-de-route/rapide/merge_rapide.py . /tmp/rapide.json
python3 -I feuille-de-route/rapide/voyages.py .

# Livres de bibliothèque (cache Wowhead FR dans feuille-de-route/livres/wowhead-fr.json)
python3 -I feuille-de-route/livres/build_livres.py

# Régénérer Plan.lua
python3 -I feuille-de-route/sync.py --no-sv
```

</details>

<details>
<summary><strong>Contraintes techniques WoW Forever & règles du dépôt</strong></summary>

- **Ne jamais éditer `Chillax/Plan.lua` à la main** : modifier `feuille-de-route/plan.json`, puis lancer `sync.py --no-sv`.
- **Lua 5.1 strict** (`Interface: 16001`), vérifié par `luaparse` (et `.luacheckrc` fourni).
- **Spécificités Forever** : utiliser `C_SkillInfo` (plus de `GetSkillLineInfo`), `C_QuestLog.GetQuestTimers` (`{ questID, questTimer }`) et `C_QuestLog.IsFailed`. Quatre cartes diffèrent de Classic (Hurlevent, Carmines, Maleterres de l’Est, Mulgore).
- **Combat** : ne jamais manipuler `Questie_BaseFrame` en combat.
- **Boutons sécurisés** (objets de quête) : enfants de `UIParent`, jamais ancrés au cadre de guidage ; tout changement en combat attend `PLAYER_REGEN_ENABLED`.
- **Distribution** : `.pkgmeta` + `.github/workflows/release.yml` (`BigWigsMods/packager` sur tag `v*`).

</details>
