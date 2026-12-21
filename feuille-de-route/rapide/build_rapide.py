"""Construit plan.rapide (route Ultra fast) depuis le squelette, QuestieDB Forever et l'XP mesurée.

  python3 -I build_rapide.py <skeleton.json> <out.json>
"""
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import autoroute
from voyages import VOYAGES  # noqa: E402
from ordre import ordonner  # noqa: E402

# Lieux connus (repère Forever, celui de QuestieDB) : un hub à moins de 9 unités prend ce nom.
LIEUX = {
    1429: [("L'abbaye de Comté-du-Nord", 48, 41), ("Comté-de-l'Or", 43, 66), ("La tour d'Azora", 65, 69),
           ("Le val d'Est", 81, 66), ("La garnison du ruisseau de l'ouest", 24, 74)],
    1436: [("La Colline des sentinelles", 56, 48), ("La ferme des Saldean", 56, 31),
           ("La ferme des Froncebouille", 59, 19), ("Ruisselune", 43, 68)],
    1432: [("Thelsamar", 35, 48)],
    1439: [("Auberdine", 37, 44)],
    1440: [("Astranaar", 36, 49), ("Le refuge de Vent-argent", 50, 67)],
    1437: [("Le port de Menethil", 10, 60)],
    1431: [("Sombre-Comté", 75, 46), ("La colline des Corbeaux", 18, 56)],
    1434: [("Baie-du-Butin", 27, 77), ("Le camp rebelle", 38, 4), ("L'expédition Nesingwary", 35, 11)],
    1424: [("Austrivage", 51, 58)],
    1417: [("Le Refuge de l'Ornière", 46, 46)],
    2548: [("Le donjon de Fort-Lointain", 62, 81), ("Le port gobelin", 79, 54)],
    1446: [("Gadgetzan", 52, 28), ("Port Gentepression", 67, 22)],
    1444: [("Le bastion de Feathermoon", 31, 43), ("Thalanaar", 89, 46)],
    1449: [("Le refuge des Marshal", 44, 8)],
    1425: [("Le nid-de-l'Aigle", 14, 45)],
    1427: [("La halte du Thorium", 38, 28)],
    1419: [("Le Rempart-du-Néant", 66, 20)],
    1448: [("Le Sanctuaire d'émeraude", 51, 82), ("La clairière de Griffebranche", 62, 24)],
    1447: [("La pointe de Talrendis", 12, 78)],
    1452: [("Long-guet", 61, 38), ("Le camp de Donova Snowden", 31, 45)],
    1422: [("Le camp du Noroît", 43, 84)],
    1423: [("La chapelle de l'Espoir de Lumière", 72, 49)],
}

META = {
    "r-nord": ("La vallée de Comté-du-Nord", "Forêt d'Elwynn · abbaye de Comté-du-Nord", "INV_Misc_Book_09", None,
               "Prends chaque quête dès qu'elle apparaît, fais-les ensemble et rends tout d'un coup à l'abbaye. "
               "Ne t'attarde pas : le paysage t'attend sur la route normale."),
    "r-elwynn": ("Elwynn : Comté-de-l'Or et l'est", "Forêt d'Elwynn · Comté-de-l'Or", "INV_Misc_Candle_01",
                 "Descends au sud de l'abbaye jusqu'à Comté-de-l'Or ; lie ta pierre de foyer à l'auberge.",
                 "Comté-de-l'Or, puis l'est de la forêt et la garnison de l'ouest. Les hubs s'enchaînent par le "
                 "chemin le plus court, sans sauter de niveau : prends tout un hub, fais-le, rends-le, passe au suivant."),
    "r-marche": ("La Marche de l'Ouest", "Marche de l'Ouest · Colline des sentinelles", "INV_Gizmo_02",
                 "À l'ouest de Comté-de-l'Or par la route ; prends le point de vol de la Colline des sentinelles.",
                 "Les fermes du nord en passant, puis la Colline et les quêtes de Forever d'Alba Fairmoon. "
                 "Ni la chasse au trésor du capitaine Sander ni les Mortemines : trop de marche ou un groupe."),
    "r-loch": ("Loch Modan : Thelsamar", "Loch Modan · Thelsamar", "INV_Pick_02",
               "Vol pour Hurlevent, tram jusqu'à Forgefer, puis à l'est à travers Dun Morogh ; prends le point de vol "
               "de Thelsamar.",
               "Thelsamar regroupe presque tout ; le reste est au nord, vers le barrage, et à l'est. Rends tout avant "
               "de partir : la suite est de l'autre côté de la mer."),
    "r-sombrivage": ("Sombrivage : Auberdine", "Sombrivage · Auberdine", "Spell_Nature_Tranquility",
                     "Du Loch Modan, au nord-ouest par Dun Algaz jusqu'au port de Menethil (prends son point de vol), "
                     "puis le bateau pour Auberdine. Lie ta pierre de foyer à Auberdine.",
                     "La zone la plus riche de Forever entre 11 et 20 : plus de 60 quêtes solo, d'Auberdine au "
                     "bosquet des Anciens."),
    "r-orneval": ("Orneval : Astranaar", "Orneval · Astranaar", "Spell_Nature_ResistNature",
                  "Au sud de Sombrivage par la route, jusqu'à Astranaar ; prends le point de vol.",
                  "Astranaar et le refuge de Vent-argent font l'essentiel. Les quêtes au-dessus de 27 viennent en "
                  "dernier."),
    "r-paluns": ("Les Paluns : Menethil", "Paluns · port de Menethil", "Spell_Nature_ResistNature",
                 "Vol pour Auberdine, puis le bateau pour Menethil.",
                 "Menethil, puis l'intérieur de la zone. Les quêtes d'élites et de donjon sont déjà retirées."),
    "r-penombre": ("Le Bois de la Pénombre : Sombre-Comté", "Bois de la Pénombre · Sombre-Comté",
                   "Spell_Shadow_Twilight",
                   "Vol pour Hurlevent, puis à l'est par Elwynn jusqu'à Sombre-Comté ; prends le point de vol.",
                   "Sombre-Comté d'abord, puis l'ouest de la forêt et la colline des Corbeaux."),
    "r-strangle": ("Strangleronce (1/2) : camp rebelle et Nesingwary", "Strangleronce · expédition Nesingwary",
                   "Ability_Mount_JungleTiger",
                   "Vol pour Sombre-Comté, puis au sud vers le camp rebelle.",
                   "Passage court (30–34) : chasses de Nesingwary et camp rebelle uniquement, avant d'aller à "
                   "Arathi et aux Terres ingrates. Prends le vol de Baie-du-Butin si tu descends."),
    "r-hautebrande": ("Hautebrande : Austrivage", "Contreforts de Hautebrande · Austrivage",
                      "INV_Misc_Head_Murloc_01",
                      "Vol pour Menethil, puis le bateau de Forever pour Austrivage ; prends le point de vol.",
                      "Fait avant Strangleronce pour ne pas laisser ses quêtes 27–32 devenir grises. Inclus les "
                      "quêtes d'Alterac qui partent d'Austrivage."),
    "r-arathi": ("Hautes-terres Arathies", "Hautes-terres Arathies · Refuge de l'Ornière", "INV_Banner_02",
                 "D'Austrivage, à l'est par la route jusqu'au Refuge de l'Ornière ; prends le point de vol.",
                 "Le Refuge de l'Ornière et les quêtes de Forever au donjon de Stromgarde, sans ses élites."),
    "r-ingrates": ("Les Terres ingrates", "Terres ingrates", "INV_Pick_02",
                   "Vol pour Thelsamar, puis au sud par la route jusqu'aux Terres ingrates.",
                   "Pas de ville Alliance : les quêtes sont réparties entre petits camps. Fais-les par paquets, puis "
                   "file à l'est vers les Rives Claires."),
    "r-rives": ("Les Rives Claires : Fort-Lointain", "Rives Claires · donjon de Fort-Lointain",
                "Spell_Holy_SealOfValor",
                "À l'est des Terres ingrates ; prends le point de vol de Fort-Lointain, au sud.",
                "La zone ajoutée par Forever est la plus rentable de 36 à 45 : près de 80 quêtes solo. Son port "
                "gobelin, sur la côte est, te servira pour Tanaris."),
    "r-strangle2": ("Strangleronce (2/2) : Baie-du-Butin", "Strangleronce · Baie-du-Butin", "INV_Misc_Fish_02",
                    "Vol pour Baie-du-Butin.",
                    "Deuxième passage : Baie-du-Butin, la côte et la fin des chasses de Nesingwary."),
    "r-hinterlands": ("Les Hinterlands : nid-de-l'Aigle", "Hinterlands · nid-de-l'Aigle", "INV_Feather_07",
                      "Vol pour Austrivage ou Refuge de l'Ornière, puis au nord-est jusqu'au nid-de-l'Aigle.",
                      "Gros bloc de quêtes autour du nid-de-l'Aigle avant la Gorge des Vents brûlants."),
    "r-gorge": ("Gorge des Vents brûlants", "Gorge des Vents brûlants · halte du Thorium", "INV_Misc_Gem_Ruby_01",
                "Vol pour Forgefer puis Thelsamar / Loch Modan, au sud-ouest jusqu'à la halte du Thorium.",
                "Zone très compacte et rentable (46–50), pilier des routes rapides Alliance."),
    "r-foudroyees": ("Les Terres Foudroyées", "Terres Foudroyées · Rempart-du-Néant", "INV_Misc_Horn_01",
                     "Vol pour Hurlevent puis Sombre-Comté, à l'est par le Défilé de Deuillevent.",
                     "Ramasse tous les objets animaux en une seule boucle avant les Maleterres."),
    "r-tanaris": ("Tanaris : Gadgetzan", "Tanaris · Gadgetzan", "INV_Drink_Waterskin_01",
                  "Vol pour Fort-Lointain, puis le bateau du port gobelin des Rives Claires pour Port Gentepression ; "
                  "Gadgetzan est au nord-ouest.",
                  "Gadgetzan et Port Gentepression. Lie ta pierre de foyer à Gadgetzan : Feralas et Un'Goro partent "
                  "de là."),
    "r-feralas": ("Feralas : bastion de Feathermoon", "Feralas · bastion de Feathermoon", "Spell_Nature_Starfall",
                  "De Gadgetzan, au nord par Mille pointes puis à l'ouest jusqu'à Feralas ; le bastion est sur l'île, "
                  "en face de la côte Oubliée.",
                  "Le bastion de Feathermoon et l'est de la forêt. Donjons et élites sont déjà retirés."),
    "r-ungoro": ("Le cratère d'Un'Goro", "Un'Goro · refuge des Marshal", "Ability_Hunter_Pet_Raptor",
                 "À l'ouest de Tanaris, le chemin descend dans le cratère ; le refuge des Marshal est au nord.",
                 "Presque tout part du refuge des Marshal. Ramasse les cristaux de puissance en chemin."),
    "r-gangrebois": ("Gangrebois", "Gangrebois · Sanctuaire d'émeraude", "Spell_Shadow_DarkRitual",
                     "Vol pour Astranaar, puis au nord à pied jusqu'au Sanctuaire d'émeraude.",
                     "Le Sanctuaire d'émeraude au sud, puis la clairière de Griffebranche au nord."),
    "r-azshara": ("Azshara : la pointe de Talrendis", "Azshara · pointe de Talrendis", "INV_Misc_Spyglass_02",
                  "D'Astranaar, à l'est à travers la forêt jusqu'à Azshara ; prends le point de vol de la pointe de "
                  "Talrendis.",
                  "Une zone que peu de monde fait : ses quêtes sont libres et bien payées."),
    "r-berceau": ("Berceau-de-l'Hiver : Long-guet (renfort)", "Berceau-de-l'Hiver · Long-guet", "Spell_Frost_IceStorm",
                  "Vol pour le mont Hyjal ou Long-guet (depuis Orneval / tunnel des Grumegueules).",
                  "Complément si tu n'es pas encore 60 après les Maleterres et Hyjal."),
    "r-hyjal": ("Le mont Hyjal", "Mont Hyjal", "Spell_Nature_ProtectionformNature",
                "Depuis le Berceau-de-l'Hiver, par la gorge qui monte au mont Hyjal.",
                "La zone ajoutée par Forever pèse plus de 500 000 XP de quêtes entre 55 et 60 : la meilleure fin de "
                "route (remplace avantageusement Gangrebois et Azshara)."),
    "r-maleterres-o": ("Maleterres de l'Ouest : camp du Noroît", "Maleterres de l'Ouest · camp du Noroît",
                       "Spell_Shadow_PlagueCloud",
                       "Bateau d'Auberdine pour Hurlevent, vol pour Austrivage, puis au nord jusqu'au camp du Noroît.",
                       "Si le mont Hyjal ne t'a pas mené à 60 : les quêtes de l'Aube d'argent au camp du Noroît."),
    "r-maleterres-e": ("Maleterres de l'Est", "Maleterres de l'Est · chapelle de l'Espoir de Lumière",
                       "Spell_Holy_HolyBolt",
                       "À l'est des Maleterres de l'Ouest jusqu'à la chapelle ; prends le point de vol.",
                       "Les dernières quêtes avant 60."),
}

ZONES = {1429: "Forêt d'Elwynn", 1436: "Marche de l'Ouest", 1432: "Loch Modan", 1439: "Sombrivage", 1440: "Orneval",
         1437: "Paluns", 1431: "Bois de la Pénombre", 1434: "Strangleronce", 1424: "Contreforts de Hautebrande",
         1416: "Montagnes d'Alterac", 1417: "Hautes-terres Arathies", 1418: "Terres ingrates", 2548: "Rives Claires",
         1446: "Tanaris", 1444: "Feralas", 1449: "Cratère d'Un'Goro", 1448: "Gangrebois", 1447: "Azshara",
         1425: "Hinterlands", 1427: "Gorge des Vents brûlants", 1419: "Terres Foudroyées",
         1452: "Berceau-de-l'Hiver", 2482: "Mont Hyjal", 1422: "Maleterres de l'Ouest", 1423: "Maleterres de l'Est"}


def dist(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def direction(pos):
    dx, dy = pos[0] - 50, pos[1] - 50
    ns = "nord" if dy < -12 else ("sud" if dy > 12 else "")
    ew = "est" if dx > 12 else ("ouest" if dx < -12 else "")
    if not ns and not ew:
        return "Le centre de la zone"
    word = "-".join(w for w in (ns, ew) if w)
    return ("L'" if word[0] in "aeiou" else "Le ") + f"{word} de la zone"


def place_name(m, pos):
    best = None
    for name, x, y in LIEUX.get(m, []):
        d = dist(pos, (x, y))
        if d < 9 and (best is None or d < best[0]):
            best = (d, name)
    return best[1] if best else None


def merge_hubs(hubs):
    """Les hubs d'un même lieu fusionnent ; les petits (1-2 quêtes, sans lieu) rejoignent le plus proche."""
    named, loose = {}, []
    for h in hubs:
        if not h["pos"] or h["pos"] == (0, 0):
            loose.append(h)
            continue
        name = place_name(h["map"], h["pos"])
        if name:
            key = (h["map"], name)
            if key in named:
                named[key]["quests"] += h["quests"]
                named[key]["xp"] += h["xp"]
                named[key]["givers"] += h["givers"]
            else:
                named[key] = dict(h, name=name, quests=list(h["quests"]), givers=list(h["givers"]))
        else:
            loose.append(h)
    majors = list(named.values()) + [dict(h, name=None, quests=list(h["quests"])) for h in loose
                                     if len(h["quests"]) >= 3 and h["pos"] != (0, 0)]
    minors = [h for h in loose if len(h["quests"]) < 3 or h["pos"] == (0, 0)]
    for h in minors:
        if not majors:
            majors.append(dict(h, name=None, quests=list(h["quests"])))
            continue
        same = [m for m in majors if m["map"] == h["map"]] or majors
        target = min(same, key=lambda m: dist(m["pos"], h["pos"]) if h["pos"] != (0, 0) else 0)
        if h["pos"] != (0, 0) and dist(target["pos"], h["pos"]) > 30:
            majors.append(dict(h, name=None, quests=list(h["quests"])))
            continue
        for q in h["quests"]:
            q["chemin"] = True
        target["quests"] += h["quests"]
        target["xp"] += h["xp"]
    return majors


def item_started(data, qid):
    """Quête lancée par un objet (butin, livre, bouteille) : aucun PNJ ni objet du décor ne la donne.
    Elle ne se prend pas au hub ; si l'objet tombe, elle compte, sinon elle ne bloque pas l'étape."""
    starts = data.db["Quest"].get(qid, {}).get(2) or {}
    if isinstance(starts, dict):
        npcs, objects, items = starts.get(1), starts.get(2), starts.get(3)
    else:
        npcs, objects, items = (list(starts) + [None] * 3)[:3]
    return bool(items) and not npcs and not objects


def build_phase(skel, res, data):
    title, zone, icon, trajet, why = META[skel["id"]]
    hubs = merge_hubs(res["hubs"])
    levels = sorted(q["lvl"] for h in hubs for q in h["quests"])
    lo = levels[len(levels) // 4]
    hi = levels[(len(levels) * 3) // 4]
    rng = [max(1, lo - 2), min(60, hi + 1)]
    if skel["id"] == "r-nord":
        rng = [1, 5]
    hubs.sort(key=lambda h: (min(q["lvl"] for q in h["quests"]), -len(h["quests"])))
    steps = []
    for index, h in enumerate(hubs, 1):
        qs = sorted(h["quests"], key=lambda q: (q["lvl"], q["id"]))
        if h["name"]:
            name = h["name"]
        else:
            name = f"{direction(h['pos'])} ({round(h['pos'][0])}, {round(h['pos'][1])})"
        n = len(qs)
        a, b = qs[0]["lvl"], qs[-1]["lvl"]
        chemin = sum(1 for q in qs if q.get("chemin"))
        xp = f"{sum(q['xp'] for q in qs) // 100 * 100:,}".replace(",", " ")
        detail = f"Niveau {a}" + (f" à {b}" if b != a else "") + f", environ {xp} XP de quêtes."
        if chemin:
            detail += f" Dont {chemin} un peu à l'écart, à prendre en chemin."
        m = h["map"] or skel["maps"][0]
        step = {
            "id": f"{skel['id']}-{index}",
            "label": f"{name} : {n} quête{'s' if n > 1 else ''}",
            "quests": [q["id"] for q in qs],
            # Une quête grise ou trop haute pour le niveau réel du perso ne bloque pas le hub.
            "niveaux": [q["lvl"] for q in qs],
            "requis": [q.get("req") or 0 for q in qs],
            "detail": detail,
        }
        bonus = [q["id"] for q in qs if item_started(data, q["id"])]
        if bonus:
            step["bonus"] = bonus
        core = n - len(bonus)
        if core >= 5:
            step["marge"] = core // 5  # une quête sur cinq peut être lâchée sans bloquer l'étape
        if h["pos"] and h["pos"] != (0, 0):
            step["ou"] = [{"zone": ZONES.get(m, ""), "map": m, "x": h["pos"][0], "y": h["pos"][1],
                           "nom": h["name"] or direction(h["pos"])}]
        steps.append(step)
    # Les identifiants suivent le niveau (rang ci-dessus) ; l'ordre de la liste suit le trajet le plus court.
    steps = ordonner(steps)
    phase = {
        "id": skel["id"],
        "title": title,
        "when": f"Niveau {rng[0]} à {rng[1]}",
        "range": rng,
        "zone": zone,
        "maps": skel["maps"],
        "icon": icon,
        "why": why,
        "rapide": True,
        "steps": steps,
    }
    if trajet:
        phase["trajet"] = trajet
    if skel["id"] in VOYAGES:
        phase["voyage"] = VOYAGES[skel["id"]]
    return phase


def main():
    skeleton = json.loads(Path(sys.argv[1]).read_text())
    router = autoroute.Router()
    results = router.run(skeleton)
    phases = [build_phase(s, r, router.d) for s, r in zip(skeleton, results)]
    Path(sys.argv[2]).write_text(json.dumps(phases, ensure_ascii=False, indent=1))
    for p, r in zip(phases, results):
        print(f"{p['id']:<16} {p['when']:<16} sim {r['start']}-{r['end']}  {len(p['steps'])} étapes  "
              f"{sum(len(s['quests']) for s in p['steps'])} quêtes")


if __name__ == "__main__":
    main()
