#!/usr/bin/env python3
"""Durées de vol calculées depuis les tables du client -> Chillax/Domain/FlightData.lua.

    python3 -I tools/vols.py DOSSIER

DOSSIER contient TaxiNodes.csv, TaxiPath.csv et TaxiPathNode.csv, exportés de la version installée
(https://wago.tools/db2/TaxiPath/csv?build=1.60.1.71542, etc.). La durée d'une ligne est la longueur de son
tracé divisée par la vitesse des montures de vol ; une correspondance prend le chemin le plus court.
Les durées que Chillax mesure en vol passent toujours avant celles-ci.
"""
import collections
import csv
import heapq
import math
import pathlib
import sys

VITESSE = 30.0  # mètres (yards) par seconde
FACTIONS = {"Alliance": 1, "Horde": 2}
# Hors réseau courant : vallée d'Alterac, vols de druide à Reflet-de-Lune, tours des Maleterres.
EXCLUS = {59, 60, 62, 63, 84, 85, 86, 87}
SORTIE = pathlib.Path(__file__).resolve().parent.parent / "Chillax/Domain/FlightData.lua"


def lire(dossier, table):
    with open(pathlib.Path(dossier) / f"{table}.csv", encoding="utf-8", newline="") as fichier:
        return list(csv.DictReader(fichier))


def lignes(dossier):
    traces = collections.defaultdict(list)
    for r in lire(dossier, "TaxiPathNode"):
        point = (float(r["Loc_0"]), float(r["Loc_1"]), float(r["Loc_2"]))
        traces[r["PathID"]].append((int(r["NodeIndex"]), r["ContinentID"], point))
    for r in lire(dossier, "TaxiPath"):
        trace = sorted(traces[r["ID"]])
        longueur = sum(math.dist(a[2], b[2]) for a, b in zip(trace, trace[1:]) if a[1] == b[1])
        if longueur:
            yield int(r["FromTaxiNode"]), int(r["ToTaxiNode"]), longueur


def depuis(depart, voisins):
    cout, file = {depart: 0.0}, [(0.0, depart)]
    while file:
        c, n = heapq.heappop(file)
        if c > cout[n]:
            continue
        for suivant, longueur in voisins[n]:
            if c + longueur < cout.get(suivant, math.inf):
                cout[suivant] = c + longueur
                heapq.heappush(file, (cout[suivant], suivant))
    del cout[depart]
    return cout


def main(dossier):
    noeuds = {int(r["ID"]): r for r in lire(dossier, "TaxiNodes")}
    toutes = list(lignes(dossier))
    out = ["-- Généré par tools/vols.py depuis les tables du client (tracés de vol) : ne pas modifier à la main.",
           "-- Durées de vol en secondes, par faction puis ID de nœud de vol.",
           "", "local _, ns = ...", "", "ns.FLIGHT_DATA = {"]
    for faction, bit in FACTIONS.items():
        ici = {i for i, r in noeuds.items() if int(r["Flags"]) & bit and i not in EXCLUS and not r["Name_lang"].startswith("zz")}
        voisins = collections.defaultdict(list)
        for a, b, longueur in toutes:
            if a in ici and b in ici:
                voisins[a].append((b, longueur))
        out.append(f"    {faction} = {{")
        for i in sorted(ici):
            durees = depuis(i, voisins)
            if durees:
                corps = "".join(f", [{j}] = {round(d / VITESSE)}" for j, d in sorted(durees.items()))
                out.append(f'        [{i}] = {{ name = "{noeuds[i]["Name_lang"]}"{corps} }},')
        out.append("    },")
        print(faction, len(ici), "points de vol")
    SORTIE.write_text("\n".join(out + ["}", ""]), encoding="utf-8")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
