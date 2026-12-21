"""Trajets de la route Ultra fast, étape par étape, pour le guidage en jeu.

Chaque phase rapide porte `voyage`, la liste ordonnée des étapes pour rejoindre sa zone :

  vol     voler vers `lieu` (carte `vers`) depuis le maître de vol le plus proche ;
  marche  à pied depuis `sur`, par les cartes `par`, jusqu'à `vers` ; `x`, `y` (sur `sur`) : un passage
          obligé (tunnel) ; `pnj` : le point d'arrivée, sinon le hub en cours ;
  bateau, tram
          embarquer sur `sur` pour `vers` ; quai : `pnj` (un PNJ du quai) ou `x`, `y` ;
  pv      prendre le point de vol (`pnj`) sur `sur` ;
  foyer   lier sa pierre de foyer chez l'aubergiste `pnj`, à `lieu` (nom que rend GetBindLocation).

`texte` est le titre court du cadre, `note` le détail sous la flèche. pv et foyer sur une carte de la
phase se font sur place, dans le hub `etape` (le premier par défaut).

Les quais viennent de PNJ de QuestieDB Forever : aucun guide ne donne de coordonnées pour Menethil,
Auberdine ni le port de Hurlevent, et la carte Forever de Hurlevent ne situe pas le tram.

  python3 -I voyages.py <repo>   # range les trajets et les maîtres de vol dans plan.json
"""
import json
import sys
from pathlib import Path

ELWYNN, MARCHE, HURLEVENT, FORGEFER, DUN_MOROGH, LOCH = 1429, 1436, 1453, 1455, 1426, 1432
PALUNS, SOMBRIVAGE, ORNEVAL, PENOMBRE, STRANGLE = 1437, 1439, 1440, 1431, 1434
HAUTEBRANDE, ARATHI, INGRATES, RIVES, TANARIS = 1424, 1417, 1418, 2548, 1446
MILLE_POINTES, FERALAS, UNGORO, AZSHARA, GANGREBOIS = 1441, 1444, 1449, 1447, 1448
HINTERLANDS, GORGE, FOUDROYEES = 1425, 1427, 1419
BERCEAU, HYJAL, MALETERRES_O, MALETERRES_E = 1452, 2482, 1422, 1423


def vol(vers, lieu, note=None):
    leg = {"type": "vol", "vers": vers, "lieu": lieu, "texte": f"Vol pour {lieu}"}
    if note:
        leg["note"] = note
    return leg


def pv(sur, pnj, lieu, etape=None):
    leg = {"type": "pv", "sur": sur, "pnj": pnj, "texte": f"Point de vol : {lieu}"}
    if etape:
        leg["etape"] = etape
    return leg


VOYAGES = {
    "r-elwynn": [
        {"type": "foyer", "sur": ELWYNN, "pnj": 295, "lieu": "Comté-de-l'Or",
         "texte": "Foyer à Comté-de-l'Or", "note": "l'auberge de la Fiole et du Lion"},
    ],
    "r-marche": [
        {"type": "marche", "sur": ELWYNN, "vers": MARCHE, "texte": "À pied : Marche de l'Ouest",
         "note": "à l'ouest de Comté-de-l'Or par la route"},
        pv(MARCHE, 523, "la Colline"),
    ],
    "r-loch": [
        vol(HURLEVENT, "Hurlevent", "pas encore ce vol ? à pied, au nord-est par Elwynn"),
        pv(HURLEVENT, 352, "Hurlevent"),
        {"type": "tram", "sur": HURLEVENT, "vers": FORGEFER, "texte": "Tram pour Forgefer",
         "note": "entrée dans le quartier des Nains"},
        {"type": "marche", "sur": FORGEFER, "par": [DUN_MOROGH], "vers": LOCH, "pnj": 1572,
         "texte": "À pied : Loch Modan", "note": "à l'est à travers Dun Morogh"},
        pv(LOCH, 1572, "Thelsamar"),
    ],
    "r-sombrivage": [
        {"type": "marche", "sur": LOCH, "vers": PALUNS, "pnj": 1571, "texte": "À pied : Menethil",
         "note": "au nord-ouest par Dun Algaz"},
        pv(PALUNS, 1571, "Menethil"),
        {"type": "bateau", "sur": PALUNS, "vers": SOMBRIVAGE, "pnj": 12657, "texte": "Bateau pour Auberdine",
         "note": "il passe par Austrivage : reste à bord"},
        pv(SOMBRIVAGE, 3841, "Auberdine"),
        {"type": "foyer", "sur": SOMBRIVAGE, "pnj": 6737, "lieu": "Auberdine", "texte": "Foyer à Auberdine",
         "note": "l'auberge d'Auberdine"},
    ],
    "r-orneval": [
        {"type": "marche", "sur": SOMBRIVAGE, "vers": ORNEVAL, "pnj": 4267, "texte": "À pied : Astranaar",
         "note": "au sud de Sombrivage par la route"},
        pv(ORNEVAL, 4267, "Astranaar"),
    ],
    "r-paluns": [
        vol(SOMBRIVAGE, "Auberdine"),
        {"type": "bateau", "sur": SOMBRIVAGE, "vers": PALUNS, "pnj": 12656, "texte": "Bateau pour Menethil",
         "note": "demande le quai au garde"},
    ],
    "r-penombre": [
        vol(HURLEVENT, "Hurlevent"),
        {"type": "marche", "sur": HURLEVENT, "par": [ELWYNN], "vers": PENOMBRE, "pnj": 2409,
         "texte": "À pied : Sombre-Comté", "note": "à l'est par Elwynn, puis au sud"},
        pv(PENOMBRE, 2409, "Sombre-Comté"),
    ],
    "r-strangle": [
        vol(PENOMBRE, "Sombre-Comté"),
        {"type": "marche", "sur": PENOMBRE, "vers": STRANGLE, "texte": "À pied : Strangleronce",
         "note": "au sud de Sombre-Comté, la route descend dans la jungle"},
        pv(STRANGLE, 2859, "Baie-du-Butin", etape="r-strangle-2"),
    ],
    "r-hautebrande": [
        vol(PALUNS, "Menethil"),
        {"type": "bateau", "sur": PALUNS, "vers": HAUTEBRANDE, "pnj": 12657, "texte": "Bateau pour Austrivage",
         "note": "la boucle de Forever : Austrivage, puis Auberdine"},
        pv(HAUTEBRANDE, 2432, "Austrivage"),
    ],
    "r-arathi": [
        {"type": "marche", "sur": HAUTEBRANDE, "vers": ARATHI, "pnj": 2835, "texte": "À pied : Refuge de l'Ornière",
         "note": "d'Austrivage, à l'est par la route"},
        pv(ARATHI, 2835, "l'Ornière"),
    ],
    "r-ingrates": [
        vol(LOCH, "Thelsamar"),
        {"type": "marche", "sur": LOCH, "vers": INGRATES, "texte": "À pied : Terres ingrates",
         "note": "au sud par la route"},
    ],
    "r-rives": [
        {"type": "marche", "sur": INGRATES, "vers": RIVES, "texte": "À pied : Rives Claires",
         "note": "à l'est des Terres ingrates"},
        pv(RIVES, 257087, "Fort-Lointain"),
    ],
    "r-strangle2": [
        vol(STRANGLE, "Baie-du-Butin"),
        pv(STRANGLE, 2859, "Baie-du-Butin"),
    ],
    "r-tanaris": [
        vol(RIVES, "Fort-Lointain"),
        {"type": "bateau", "sur": RIVES, "vers": TANARIS, "pnj": 259961, "texte": "Bateau pour Tanaris",
         "note": "port gobelin, vers Port Gentepression"},
        pv(TANARIS, 7823, "Gadgetzan"),
    ],
    "r-feralas": [
        {"type": "marche", "sur": TANARIS, "par": [MILLE_POINTES], "vers": FERALAS, "pnj": 8019,
         "texte": "À pied : Feathermoon", "note": "au nord par Mille pointes, puis à l'ouest ; bac de la côte Oubliée"},
        pv(FERALAS, 8019, "Feathermoon"),
    ],
    "r-hinterlands": [
        vol(HAUTEBRANDE, "Austrivage"),
        {"type": "marche", "sur": HAUTEBRANDE, "vers": HINTERLANDS, "pnj": 8018,
         "texte": "À pied : nid-de-l'Aigle", "note": "au nord-est d'Austrivage"},
        pv(HINTERLANDS, 8018, "nid-de-l'Aigle"),
    ],
    "r-gorge": [
        vol(LOCH, "Thelsamar"),
        {"type": "marche", "sur": LOCH, "vers": GORGE, "pnj": 2941,
         "texte": "À pied : le Thorium", "note": "à l'ouest du Loch Modan, par les Badlands ou la porte"},
        pv(GORGE, 2941, "le Thorium"),
    ],
    "r-ungoro": [
        vol(TANARIS, "Gadgetzan"),
        {"type": "marche", "sur": TANARIS, "vers": UNGORO, "pnj": 10583, "texte": "À pied : Un'Goro",
         "note": "à l'ouest de Tanaris, le chemin descend dans le cratère"},
        pv(UNGORO, 10583, "Marshal"),
    ],
    "r-foudroyees": [
        vol(PENOMBRE, "Sombre-Comté"),
        {"type": "marche", "sur": PENOMBRE, "vers": FOUDROYEES, "pnj": 8609,
         "texte": "À pied : Rempart-du-Néant", "note": "à l'est par le Défilé de Deuillevent et le Marais des Chagrins"},
        pv(FOUDROYEES, 8609, "Rempart"),
    ],
    "r-berceau": [
        vol(ORNEVAL, "Astranaar"),
        {"type": "marche", "sur": ORNEVAL, "par": [GANGREBOIS], "vers": BERCEAU, "x": 65.2, "y": 7.9, "pnj": 11138,
         "texte": "À pied : Long-guet", "note": "nord d'Orneval, puis tunnel des Grumegueules"},
        pv(BERCEAU, 11138, "Long-guet"),
    ],
    "r-hyjal": [
        vol(BERCEAU, "Long-guet"),
        {"type": "marche", "sur": BERCEAU, "vers": HYJAL, "texte": "À pied : mont Hyjal",
         "note": "au sud de Long-guet, par la gorge qui monte au mont"},
    ],
    "r-maleterres-o": [
        vol(SOMBRIVAGE, "Auberdine"),
        {"type": "bateau", "sur": SOMBRIVAGE, "vers": HURLEVENT, "pnj": 12656, "texte": "Bateau pour Hurlevent",
         "note": "demande le quai au garde"},
        vol(HAUTEBRANDE, "Austrivage"),
        {"type": "marche", "sur": HAUTEBRANDE, "vers": MALETERRES_O, "pnj": 12596, "texte": "À pied : camp du Noroît",
         "note": "au nord d'Austrivage"},
        pv(MALETERRES_O, 12596, "camp du Noroît"),
    ],
    "r-maleterres-e": [
        {"type": "marche", "sur": MALETERRES_O, "vers": MALETERRES_E, "pnj": 12617, "texte": "À pied : la chapelle",
         "note": "à l'est des Maleterres de l'Ouest"},
        pv(MALETERRES_E, 12617, "la chapelle"),
    ],
}

FLIGHT_MASTER = 8  # npcFlags de QuestieDB pour l'extension de Forever


def flight_masters(db, area_map):
    """Maîtres de vol de l'Alliance, carte par carte : [{map, pnj}] (les maîtres réservés aux druides exclus)."""
    out = []
    for npc_id, npc in sorted(db["Npc"].items()):
        flags, friendly, sub = npc.get(15), npc.get(13), npc.get(14) or b""
        if not isinstance(flags, int) or not flags & FLIGHT_MASTER or friendly not in (b"A", b"AH"):
            continue
        if isinstance(sub, bytes) and sub.endswith(b"Flight Master") and sub != b"Flight Master":
            continue  # « Thunder Bluff Flight Master », « Darnassus Flight Master » : druides seulement
        for area, spots in (npc.get(7) or {}).items():
            map_id = area_map.get(area)
            if map_id and any(isinstance(p, list) and p and p[0] >= 0 for p in spots):
                out.append({"map": map_id, "pnj": npc_id})
    return out


def main():
    repo = Path(sys.argv[1]).resolve()
    sys.path.insert(0, str(repo / "feuille-de-route/rapide"))
    import qdb  # noqa: E402
    from zones import area_map  # noqa: E402

    path = repo / "feuille-de-route/plan.json"
    plan = json.loads(path.read_text())
    ids = {phase["id"]: phase for phase in plan["rapide"]}
    for phase_id, legs in VOYAGES.items():
        assert phase_id in ids, f"phase inconnue : {phase_id}"
        steps = {step["id"] for step in ids[phase_id]["steps"]}
        for leg in legs:
            assert leg.get("etape") is None or leg["etape"] in steps, f"étape inconnue : {leg['etape']}"
        ids[phase_id]["voyage"] = legs
    amap, _ = area_map()
    plan["vols"] = flight_masters(qdb.load(), amap)
    path.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n")
    print("plan.json :", sum(len(v) for v in VOYAGES.values()), "étapes de trajet,", len(plan["vols"]), "maîtres de vol")


if __name__ == "__main__":
    main()
