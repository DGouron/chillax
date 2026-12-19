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

## Ultra fast

Une seconde route pour monter vite, pensée pour les rerolls : `plan.json` → `rapide`, des phases au même
format que `phases` (`rapide: true`, `trajet` = comment rejoindre la zone). Humain, de Comté-du-Nord au niveau 60,
23 zones et environ 800 quêtes solo.

- Choix des zones et des quêtes : l'XP de quête réelle de Forever (QuestieDB `support/Forever/QuestXP/xpDB-traces.lua`,
  mesurée en jeu), sans élites, donjons, métiers ni objectifs sur une autre carte, chaînes complétées par leurs
  prérequis, détours connus retirés (trésor du capitaine Sander, escortes lointaines). Les étapes sont des hubs :
  les quêtes prises au même endroit, rangées par niveau.
- Tranches : le niveau des quêtes de chaque zone (quartiles), pas une estimation de vitesse. La simulation
  donne 58 à 60 en fin de route selon la part d'XP des monstres.
- `marge` sur une étape : nombre de quêtes qui peuvent rester de côté sans bloquer le hub (une sur cinq, comptée
  hors bonus).
- `bonus` sur une étape : quêtes lancées par un objet (butin, livre, bouteille), qu'aucun PNJ ne donne au hub.
  Elles ne comptent que si tu les as prises ou rendues, le guidage ne propose jamais d'aller les prendre, et un
  hub qui n'a plus que des bonus en attente est fait (ex. l'acte de propriété des Froncebouille).
- Niveau réel (`niveaux`, `requis` sur chaque étape, `ns.QuestBand`) : une quête grise pour toi (seuil gris de
  Classic : presque plus d'XP, et ses monstres n'en donnent plus) ou trop haute (rouge, `ns.ROUGE` niveaux
  au-dessus, ou niveau requis pas atteint : une suite qui monte trop vite) ne compte pas pour le hub. Le guidage ne
  la propose pas ; prise, il ne la fait pas faire, il la fait rendre si elle est finie. Un hub qui n'a plus que des
  quêtes trop hautes attend ton niveau (ni fait, ni passé). La route rapide ne revient pas en arrière : le hub
  quitté est coché en partant (`rapide.hub`), décochable dans l'onglet Route.
- Hub vide : en Ultra fast, un hub où il ne reste rien à prendre ni rien dans le journal pendant `ns.GUIDE.vide`
  secondes (Questie prêt) est coché tout seul, avec un message dans le chat ; décochable dans l'onglet Route.
- Une zone rapide est dépassée deux niveaux après sa tranche (`ns.FAST`), contre quatre sur la route normale.
- Réglage par perso, `ChillaxDB.perso[clé].rapide = { on, cible, relais }` : case « Ultra fast » dans l'onglet
  Route (niveau cible avec - / + / « Jusqu'à 60 »), bouton dans l'onglet Persos, `/chill rapide [niveau|off]`.
  À la cible ou décoché, la route normale reprend à ce niveau : les phases en dessous sont « passées en Ultra fast ».
- Quêtes de classe et donjons restent « à côté de la route » dans les deux modes.
- Guidage (`Guide.lua`) : le hub en cours devient une suite de gestes, prendre / faire / rendre, tirés de Questie
  (donneur ou objet du décor qui lance la quête, PNJ et objets des objectifs encore à remplir, butins compris, PNJ
  de rendu ; quêtes pas encore prenables écartées). Règle de vitesse `ns.GUIDE_ORDER` : prendre puis rendre ce
  qui est à portée (`ns.GUIDE.proche`, en % de la hauteur de la carte), puis l'objectif le plus proche, puis rendre
  et prendre le reste. Le geste se recalcule chaque seconde depuis ta position.
  - Objectifs : la flèche vise le camp le plus proche (une apparition avec au moins `ns.GUIDE.voisins` autres à
    moins de `ns.GUIDE.camp`), une apparition isolée seulement à défaut. Le cadre écrit l'objectif que vise la
    flèche (« Truand défias tué : 0/5 »), pas forcément le premier de la quête.
  - Grottes et mines : la carte est plate, alors Chillax apprend les entrées en te regardant jouer, avec n'importe
    quel perso. Passer de dehors à dedans (`IsIndoors`) dans un sous-lieu nommé enregistre l'entrée, marcher
    dedans enregistre l'étendue (`ChillaxDB.entrees[carte]`, réglages `ns.CAVE`). Un objectif dans un intérieur
    appris fait passer la flèche par l'entrée (« par l'entrée : Mine de Jango ») tant que tu es dehors.
  - Cadre « ChillaxGuide » : flèche qui tourne avec toi (`Media/fleche.tga`), distance, lieu, avancement du hub et
    quêtes en cours du hub. Clic : épingle sur la carte (et TomTom) ; clic droit : onglet Route ; glisser : déplacer.
  - Il remplace le suivi de Questie : `Questie_BaseFrame` est caché tant que le guidage tourne (jamais en combat),
    sans toucher aux réglages de Questie, qui le remontre à l'arrêt. Ses icônes de carte restent.
  - Onglet Route : carte « Dans l'ordre », la tournée du hub (`ns.GestureTour`), et deux cases. Réglage par perso
    (`rapide.guide`, `rapide.questie`, actifs par défaut), `/chill guide [on|off]`, `/chill guide questie`.
  - Trajet (`voyage` sur chaque zone, écrit dans `feuille-de-route/rapide/voyages.py`) : les étapes pour rejoindre
    la zone, vol, à pied, bateau, tram, point de vol, foyer. Hors des cartes de la zone et sans geste du hub sur ta
    carte, le cadre montre l'étape où tu en es (d'après ta carte : après la dernière étape qui y mène, la première
    qui en part), la liste des étapes et la flèche : maître de vol le plus proche (`plan.vols`, tirés de QuestieDB),
    PNJ du quai, passage obligé (tunnel), puis l'arrivée. Une cible sur une autre carte du même continent se vise
    à vol d'oiseau (`C_Map.GetWorldPosFromMapPos`), distance en km. En vol, pas de flèche.
  - Point de vol et foyer de la zone sont des gestes du hub où ils tombent (`etape`, le premier par défaut), avant
    les quêtes s'ils sont à portée. Point de vol pris : carte des vols ouverte, décollage ou atterrissage
    (`ChillaxDB.perso[clé].pv[carte]`) ; foyer : `GetBindLocation`.
  - Passages appris en marchant, avec n'importe quel perso : le dernier point d'une carte avant la suivante
    (`ChillaxDB.passages[de][vers]`, pas après un saut de plus de `ns.TRAJET.saut` mètres). La flèche d'une étape à
    pied passe par eux. Quais de Menethil, Auberdine, Hurlevent et port gobelin : des PNJ du quai, aucun guide ne
    donnant de coordonnées ; le tram de Hurlevent n'a pas de repère (texte seul).
- Régénérer après une mise à jour de QuestieDB (ordre des zones, fenêtres de niveau et quêtes écartées dans
  `feuille-de-route/rapide/squelette.json`, noms de lieux et trajets dans `build_rapide.py`) :

  ```sh
  python3 -I feuille-de-route/rapide/build_rapide.py feuille-de-route/rapide/squelette.json /tmp/rapide.json
  python3 -I feuille-de-route/rapide/merge_rapide.py . /tmp/rapide.json   # cache QuestieDB : rapide/qdb3.pickle
  python3 -I feuille-de-route/rapide/voyages.py .                         # trajets et maîtres de vol
  python3 -I feuille-de-route/sync.py
  ```

## Quêtes chronométrées

Questie affiche le chrono dans son propre suivi et cache le cadre de Blizzard. En Ultra fast, ce suivi est
caché lui aussi, et le chrono n'était plus visible nulle part. QuestieDB ne contient aucune durée : seul le jeu
la connaît (`C_QuestLog.GetQuestTimers`, qui donne `{ questID, questTimer }` sur Forever).

- `ns.QuestTimers()` (`Core.lua`) : secondes restantes par quête. `ns.QuestLog()` y ajoute `timeLeft` et `failed`
  (`C_QuestLog.IsFailed`).
- `Chrono.lua`, actif dans tous les modes :
  - à l'acceptation : un message dans le chat et au centre de l'écran, avec un son. Il donne la durée et le PNJ
    à qui rendre la quête ;
  - rappels à 5 min, 2 min, 1 min et 30 s (`ns.CHRONO.alertes`), un seul si deux seuils passent d'un coup ;
  - à l'échec : abandonner la quête et la reprendre chez son donneur ;
  - la durée de chaque chrono est retenue pour tout le compte (`ChillaxDB.chronos[questID]`). La fois suivante,
    sur n'importe quel perso, Chillax prévient dès la fenêtre du donneur (`QUEST_DETAIL`), avant que tu acceptes ;
  - le tooltip du bouton de la minicarte affiche le décompte.
- Guidage :
  - une quête chronométrée passe avant le reste (`{ timed = true }` en tête de `ns.GUIDE_ORDER`) : d'abord la
    finir, puis la rendre. C'est vrai même si elle a été prise hors de la route ou si elle est trop haute, et même
    si son PNJ est sur une autre carte (pas de bascule en mode trajet) ;
  - souplesse : un geste rapide à portée (prendre, rendre, point de vol, foyer) peut passer avant si le chrono le
    permet (`ns.ChronoDetour`). Le temps qu'il faut encore à la quête est la somme de trois choses :
    - le trajet jusqu'à son objectif, à ta vitesse (`GetUnitSpeed`, sinon `ns.CHRONO.vitesse`) ;
    - le travail restant : `ns.CHRONO.unite` secondes par monstre ou objet manquant (« 3/8 »), ou
      `ns.CHRONO.objectif` pour un objectif sans compte ;
    - le retour jusqu'au PNJ de rendu.

    On y ajoute le détour. Le geste rapide passe avant seulement si ce total, multiplié par `securite`, plus
    `reserve`, reste sous le temps qui reste. Le cadre l'annonce (« détour 20 s, le chrono tient »). La tournée
    décompte le temps passé, et sans position ou sans échelle de carte, aucun détour n'est proposé ;
  - le cadre remplace « hub x/y » par le décompte, qui passe au rouge sous `ns.CHRONO.urgent` ;
  - une quête ratée devient le geste « Reprendre ».
  - En Ultra fast hors d'un hub (pas de cadre), le suivi de Questie revient tant qu'un chrono tourne.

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

## Livres de bibliothèque

Forever reprend les livres de Season of Discovery pour toutes les classes : 40 livres dans le monde, chacun est une
quête rendue au bibliothécaire de Hurlevent (Garion Wendell, quartier des Mages ; Jennea Cannon, juste à côté, pour
les 8 livres de niveau 60). Le nombre de livres rendus débloque des paliers avec une récompense au choix : 10 (cou),
20 (anneau, niveau 20), 25 (arc, bouclier ou main gauche, niveau 35) et 35 (bouclier ou cou, niveau 50 ; d'après les
guides, QuestieDB ne relie pas encore ce palier).

- Données : `plan.json` → `livres`, écrit par `feuille-de-route/livres/build_livres.py` depuis QuestieDB (quête de
  chaque livre, objet du décor qui le donne et ses positions, paliers et récompenses) et les infobulles Wowhead
  Forever FR (noms français, stats ; réponses gardées dans `wowhead-fr.json`). XP de chaque livre : la mesure
  Forever de QuestieDB, réduite en jeu comme en Classic au-delà de 5 niveaux d'écart.
- Onglet Livres : à gauche les paliers en jalons (★ = la récompense conseillée pour ta classe), des filtres (zone,
  à trouver, sac, rendus) et deux réglages ; à droite les livres à rendre, le palier choisi avec ses récompenses
  (survol : la vraie infobulle de l'objet) et le tableau livre / où / ce qu'il rapporte. Survol d'une ligne : ce que
  le livre rapporte et le palier qu'il fait avancer ; clic : son détail ; `/chill livres` ouvre l'onglet.
- Conseil : `ns.LIVRES_POIDS`, un poids par stat et par classe (paladin : défense, endurance, bouclier d'abord) ;
  un bouclier ou un arc n'est conseillé qu'aux classes qui le portent.
- Minicarte : un repère par livre à trouver, posé par HereBeDragons-Pins (fourni par Questie et TomTom). Un livre
  de ta zone reste collé au bord quand il est loin ; un livre ailleurs n'apparaît qu'à portée. Avec un livre dans le
  sac, le bibliothécaire devient un repère. Survol : le livre, ce qu'il rapporte et les récompenses du palier visé ;
  clic : l'onglet sur ce livre.
- Annonce en chat en entrant dans une zone qui a un livre à trouver (une fois par livre et par session), ou à
  Hurlevent avec des livres à rendre. Les deux réglages valent pour le compte (`ChillaxDB.livres`).
- Régénérer après une mise à jour de QuestieDB (rafraîchir d'abord `rapide/qdb3.pickle`), puis `sync.py` :

  ```sh
  python3 -I feuille-de-route/livres/build_livres.py
  ```

## Repères Forever

- Interface 16001. QuestieDB Forever est déjà dans le cadre de cartes Forever ; quatre cartes diffèrent de Classic
  (Hurlevent, Carmines, Maleterres de l'Est, Mulgore).
- Plus de `GetSkillLineInfo` : uniquement `C_SkillInfo`.

## Multi-utilisateurs, Companion Web & Distribution

- **Synchronisation portable** : `/chill export` génère une chaîne `CHILLAX1:<base64(json)>` (sans serveur ni donnée personnelle dans Git) et `/chill import` la fusionne par horodatage dans `ChillaxDB`.
- **Spécialisation d'équipement** : `/chill spe <prot|vindicte|sacre|ombre|disc>` oriente les conseils d'équipement (livres et récompenses de route Paladin / Prêtre).
- **Companion Web (`web/`)** : application statique **Vite + React + TypeScript** déployable sur **GitHub Pages** (`.github/workflows/pages.yml`), avec parité des 8 onglets, bascule FR/EN, thème sombre/clair, import `CHILLAX1:` et glisser-déposer local de `Chillax.lua` (`SavedVariables`).
  ```sh
  cd web && npm install && npm run dev
  ```
- **Distribution de l'addon** : `.pkgmeta` + `.github/workflows/release.yml` (`BigWigsMods/packager` sur tag `v*`).
- **Variables d'environnement Python** : `WOW_FOREVER_DIR`, `WOW_ACCOUNT`, `WOW_CHAR` (ou `python3 -I feuille-de-route/sync.py --no-sv`).
