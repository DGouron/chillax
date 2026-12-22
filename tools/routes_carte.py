#!/usr/bin/env python3
"""Routes et obstacles relevés sur les cartes dessinées du jeu -> Chillax/Domain/RoadData.lua.

    python3 tools/routes_carte.py            écrit le fichier Lua
    python3 tools/routes_carte.py --check    échoue si le fichier Lua n'est pas à jour

Chaque zone donne ses points en pixels de l'image où ils ont été relevés (`repere` : décalage et échelle).
  routes    lignes brisées ; deux points proches sont le même carrefour, un bout posé sur une route s'y raccorde
  massifs   contours fermés (lacs, montagnes) : infranchissables en ligne droite
  cretes    lignes ouvertes (falaises, crêtes)
Les rivières n'y sont pas : à la nage, les traverser reste plus court qu'un détour par le pont.
Les sentiers de contournement (coins des obstacles qui se voient entre eux) sont calculés ici, pas en jeu.
"""
import math
import pathlib
import sys

GRAND = (0, 0, 20.04, 13.36)


def planche(colonne, ligne):
    return (966 * colonne, 644 * ligne, 9.66, 6.44)


ZONES = {
    1429: dict(nom="Forêt d'Elwynn", repere=planche(0, 0), routes=[
        "190,522 232,505 275,500 345,490 370,440 410,430 440,437 480,462 560,462 630,475 690,460 750,470 830,480 905,468",
        "315,320 345,345 385,375 410,430", "410,430 440,385 465,340 475,290 472,262", "790,475 785,440 812,420"]),
    1436: dict(nom="Marche de l'Ouest", repere=planche(1, 0), routes=[
        "1565,110 1527,140 1522,190 1525,250 1515,300 1530,325 1520,375 1522,420 1560,425 1615,405",
        "1525,158 1470,180 1420,188 1385,185 1350,210 1325,250 1325,285 1365,320 1382,350 1388,395 1400,415 1400,440",
        "1400,415 1440,408 1480,425 1522,420"]),
    1431: dict(nom="Bois de la Pénombre", repere=planche(0, 1), routes=[
        "75,1055 130,1045 180,1035 215,1025 265,1015 320,1030 370,1050 430,1070 500,1070 540,1085 590,1050 650,1045 "
        "700,1020 725,990 715,950 705,915 715,870 705,810 735,780 790,772 850,745 900,720",
        "205,1030 195,985 195,940 215,905 225,880", "205,1030 215,1060", "430,1070 432,1130 432,1200",
        "712,940 775,935 830,880", "720,1000 745,1040 770,1080"],
        cretes=["420,1000 370,975 340,930 335,860 375,795 450,765 540,800 590,880 565,960 500,1005 455,1005"]),
    1437: dict(nom="Les Paluns", repere=planche(1, 1), routes=[
        "1045,1010 1065,980 1100,945 1160,920 1230,895 1290,885 1350,878 1410,885 1465,900 1500,935 1535,940 1580,935 "
        "1680,950 1760,965 1810,1000 1815,1060 1790,1100 1740,1110",
        "1465,900 1440,860 1440,820 1445,770 1455,720 1465,680", "1535,940 1515,965 1520,1020 1525,1070 1500,1110 1460,1130"],
        cretes=["1190,1000 1300,1010 1420,1030", "1640,985 1745,1005 1765,1060 1650,1085"]),
    1440: dict(nom="Orneval", repere=planche(0, 2), routes=[
        "282,1370 275,1420 250,1470 245,1520 250,1565 270,1595 320,1590 360,1600 370,1640 420,1650 480,1660 560,1680 "
        "590,1720 650,1750 700,1735 740,1705 790,1730 830,1715 860,1680 855,1640 855,1605 905,1575",
        "560,1680 595,1660 625,1640 610,1580 570,1540 540,1500 540,1470", "650,1750 665,1800 663,1845",
        "245,1495 195,1485 170,1440 175,1410 195,1395", "820,1720 815,1760 800,1800"]),
    1424: dict(nom="Contreforts de Hautebrande", repere=planche(1, 2), routes=[
        "1048,1535 1065,1568 1130,1580 1190,1605 1260,1605 1310,1600 1360,1570 1430,1545 1500,1530 1560,1550 1620,1575 "
        "1690,1608 1760,1655", "1500,1530 1500,1470 1505,1410 1495,1360 1490,1340", "1505,1410 1560,1410",
        "1460,1540 1448,1590 1448,1650 1450,1720", "1745,1645 1725,1700 1665,1740", "1690,1605 1705,1555"]),
    1434: dict(nom="Vallée de Strangleronce", repere=planche(0, 0), routes=[
        "395,30 370,70 350,95 345,120 355,140 375,170 390,205 390,240 375,280 355,320 330,360 330,395 300,440 295,470 275,490",
        "390,205 420,190 420,165 390,155", "430,45 455,80 465,110 490,118"]),
    1417: dict(nom="Hautes-terres Arathies", repere=planche(1, 0), routes=[
        "1160,190 1185,235 1200,280 1225,320 1290,335 1390,360 1405,382 1470,375 1480,345 1520,315 1580,310 1620,285 1680,268 1700,250",
        "1280,190 1270,215 1230,250 1200,280", "1390,360 1400,330 1410,310 1470,270 1500,255",
        "1390,360 1390,420 1385,460 1390,500 1400,540 1405,580 1408,630", "1470,375 1500,395 1545,400 1560,375"]),
    1425: dict(nom="Les Hinterlands", repere=planche(0, 1), routes=[
        "60,1040 95,990 100,965 145,940", "225,830 240,880 240,945",
        "320,1005 345,1010 395,985 430,945 460,930 510,930 550,960 590,985 625,1010 645,1060 640,1090",
        "345,1010 348,1055", "460,930 460,890", "590,985 585,940", "600,870 610,810"]),
    1446: dict(nom="Tanaris", repere=planche(1, 1), routes=["1460,825 1510,830 1570,815 1600,795", "1230,1020 1250,1060"]),
    1449: dict(nom="Cratère d'Un'Goro", repere=planche(0, 2), routes=[],
               massifs=["440,1570 480,1550 530,1560 555,1600 540,1635 480,1650 435,1610"]),
    1423: dict(nom="Maleterres de l'Est", repere=planche(1, 2), routes=[
        "1215,1395 1235,1420 1300,1440 1390,1460 1450,1470 1470,1500 1500,1540 1500,1590 1495,1640 1480,1660 1420,1680 "
        "1340,1720 1275,1720 1200,1730 1150,1710 1110,1685 1000,1680",
        "1480,1660 1530,1700 1600,1720 1640,1730 1700,1745 1730,1730 1790,1740 1785,1690 1780,1640 1735,1620 1735,1580",
        "1450,1470 1455,1440 1465,1400 1465,1360", "1235,1420 1160,1430 1110,1455 1070,1450", "1275,1720 1285,1760 1290,1790"]),
    1432: dict(nom="Loch Modan", repere=GRAND, routes=[
        "510,130 520,200 528,300 565,345 600,420 612,490 650,550 630,610 650,670 635,750 595,800 560,870 510,900 455,940 "
        "410,1005 390,1070 360,1120", "375,220 440,245 500,275 528,300", "650,670 700,610", "410,850 435,900 455,940",
        "560,870 600,920 650,940"],
        massifs=["840,240 830,360 815,480 820,580 880,720 920,840 990,910 1050,900 1130,830 1230,740 1255,650 1200,560 "
                 "1180,430 1160,300 1110,230"]),
    1433: dict(nom="Les Carmines", repere=GRAND, routes=[
        "30,960 130,960 200,935 270,918 350,935 378,970 440,920 510,880 540,830 550,720 555,660 590,600 650,540 695,538 "
        "760,500 810,440 855,390 850,340 808,280 808,230 840,190 838,90", "200,935 200,1010 180,1060 110,1120",
        "378,970 400,1025 520,1040 700,1020 850,980 970,965 1040,895 1150,855 1220,810 1250,700 1225,640 1230,580 "
        "1150,530 1080,545 980,570 890,550 830,500 760,500", "1230,580 1300,558 1400,555 1430,480 1415,430",
        "1400,555 1480,575 1560,630 1570,720 1605,780 1610,820", "670,410 740,460 760,500",
        "1330,90 1330,200 1345,285 1480,305 1570,370 1680,385 1715,440 1735,560 1745,680 1775,780 1920,795 1955,870 1920,950"],
        massifs=["240,695 330,655 440,660 530,670 530,755 450,775 360,745",
                 "580,670 660,660 700,590 750,580 860,650 960,750 1000,705 1080,720 1130,750 1110,780 1060,785 1030,830 "
                 "1000,910 880,950 800,870 700,935 670,890 620,770 580,755"]),
    1427: dict(nom="Gorge des Vents brûlants", repere=GRAND, routes=[
        "1570,240 1500,295 1435,400 1430,490 1415,570 1375,670 1340,715 1220,780 1110,800 1065,865 1055,910 985,905 "
        "950,885 910,935 895,980", "1430,490 1300,458", "1205,787 1185,725"],
        massifs=["880,610 960,600 1030,555 1130,520 1220,495 1200,640 1090,660 1085,750 990,795 880,785 800,830 720,775 "
                 "655,740 740,675 830,705 930,690"]),
    1439: dict(nom="Sombrivage", repere=GRAND, routes=[
        "1175,300 1100,330 1000,335 940,370 925,440 850,490 845,570 810,610 805,660 830,730 800,810 810,880 825,940 "
        "830,1010 835,1060 810,1130 820,1190 880,1280", "770,595 810,610", "820,1190 755,1265"],
        cretes=["1180,400 1040,500 980,600 940,720 920,850 890,930", "910,1050 900,1180 930,1260"]),
    1418: dict(nom="Terres ingrates", repere=GRAND, routes=[
        "90,655 95,720 125,790 165,845 255,875 330,835 365,795 430,775", "60,610 100,583 200,577 270,590 350,625",
        "1060,1075 1085,1120 1103,1160 1095,1200 1103,1240"],
        massifs=["800,540 850,590 960,670 900,700 800,690 760,640", "860,780 960,760 1020,890 850,920",
                 "1320,590 1400,500 1520,500 1630,550 1520,600 1560,770 1470,780 1400,640 1330,640",
                 "1300,800 1310,740 1380,735 1450,830 1300,860", "1110,400 1190,400 1250,490 1180,570 1080,540",
                 "400,830 460,830 490,900 480,960 320,960 370,900", "150,700 190,625 240,625 280,690 230,780"]),
    2548: dict(nom="Rives Claires", repere=GRAND, routes=[
        "636,335 641,400 630,440 601,465 612,505 655,550 668,575 625,600 590,650 565,680 555,730 560,790 530,835 508,865 "
        "500,920 505,985 530,1005 590,1018 640,1045 680,1075 690,1090", "508,865 470,885 400,900 330,912 290,935 285,870 272,790",
        "290,935 278,985 290,1030 288,1065", "668,575 690,600 730,612 760,565 830,535 870,525 870,490 880,460 895,420 "
        "960,440 1000,420 1017,375 1005,345 980,320 900,325 875,360 880,400 895,420",
        "980,320 1015,285 1050,275 1085,245 1103,215 1100,205", "1050,275 1070,300 1100,322",
        "730,612 800,590 850,605 880,635 940,640 965,670 985,690 1010,715 1040,738 1075,740 1110,715 1135,670 1200,655 "
        "1260,650 1290,625 1340,660 1400,670 1440,690 1490,693 1510,690",
        "1075,740 1080,790 1120,825 1150,865 1150,900 1130,935 1135,985 1165,1015 1205,1045 1240,1085",
        "1290,625 1310,590 1320,540 1310,510 1325,490 1330,440 1350,415 1365,380 1330,340 1322,295",
        "1330,440 1380,435 1450,437 1500,415 1540,408 1570,420"],
        cretes=["760,290 740,400 780,500 825,495", "915,490 990,470 1060,410 1160,350", "780,578 880,568 1000,548 1105,528",
                "1340,535 1440,560 1560,610 1620,590", "1370,715 1480,755 1560,790", "880,840 1000,830 1110,850",
                "630,750 740,770 820,740", "640,830 720,880 760,940"]),
    1444: dict(nom="Féralas", repere=GRAND, routes=[
        "920,60 905,110 925,200 930,260 960,310 945,360 965,440 960,580 985,640 1020,675 1080,690 1140,687 1190,715 "
        "1260,712 1280,680 1330,658 1400,657 1460,640 1490,600 1530,585 1620,548 1680,555 1750,568"],
        cretes=["1180,440 1060,450 1060,600 1160,580 1250,600 1270,520", "1290,720 1300,820 1340,920", "1010,740 1040,900 1000,1000"]),
    1419: dict(nom="Terres foudroyées", repere=GRAND, routes=[
        "1045,110 1042,180 1015,270 1015,320 1062,372 1070,430 1105,480 1110,520 1135,555 1133,600 1100,635 1050,670 990,692",
        "1062,372 1120,360 1175,325 1185,265 1210,243 1250,262 1320,245"],
        cretes=["1075,190 1095,320", "1150,430 1260,445", "1020,570 1085,615", "880,570 915,680", "960,740 1070,830"]),
    1422: dict(nom="Maleterres de l'Ouest", repere=GRAND, routes=[
        "440,780 600,768 660,805 780,803 835,785 1000,755 1060,748 1200,748 1250,725 1320,685 1400,672 1500,665",
        "835,785 850,830 875,870 875,905 850,935 780,950 730,1000 728,1040 790,1065 850,1075 878,1090 880,1185",
        "850,935 950,945 995,985 1025,1050 1085,1060", "878,1090 960,1085 1025,1050",
        "1000,755 1000,690 978,590 985,565 1030,530 1085,480 1105,450 1100,380 1085,325 1040,310 960,285 890,245 870,215",
        "1000,755 1010,820 1060,880", "1360,1135 1370,1080 1400,1040"],
        # Le lac de Caer Darrow, ouvert au sud sur la chaussée de l'île.
        cretes=["1345,1122 1270,1110 1200,1120 1110,1000 1130,910 1210,860 1350,855 1420,800 1520,810 1530,870 1610,930 "
                "1600,1050 1480,1110 1385,1122", "765,940 790,880 855,850", "895,835 950,815 1000,870 1010,930", "1120,520 1180,640 1290,590 1290,500 1200,440"]),
    1452: dict(nom="Berceau-de-l'Hiver", repere=GRAND, routes=[
        "625,570 755,562 830,538 940,533 1010,490 1080,455 1110,480 1165,495 1185,530 1230,540 1275,570 1297,610 1298,668 "
        "1300,720 1250,775 1238,830 1240,860 1250,885 1230,940 1205,1005", "1080,455 1085,420 1082,340 1060,265 1020,205",
        "940,533 975,565 1012,607", "1298,668 1240,670 1180,692", "1300,440 1335,455 1350,480 1385,505"],
        cretes=["720,430 900,440 1020,470", "660,610 850,620 1000,660 1080,700 1180,800"]),
    2482: dict(nom="Mont Hyjal", repere=GRAND, routes=[
        "572,668 595,628 620,640 640,680 680,705 800,703 830,670 843,630 825,590 795,560 785,520 800,485 840,465 880,440 "
        "960,437 1025,455 1065,515 1130,520 1155,560 1175,595 1210,608 1250,600 1275,565 1340,540 1385,515 1412,540 "
        "1398,590 1400,635 1430,650 1470,635 1510,605 1580,605 1598,570 1600,525 1625,490 1660,455 1740,435 1780,430",
        "410,820 390,855 405,900 450,960 475,1020 520,1030 600,1050 680,1028 770,1020",
        "935,1130 970,1165 1060,1165 1160,1162 1210,1120 1290,1070 1390,1095 1440,1080 1480,1045 1535,1030 1560,990 "
        "1590,960 1635,948 1690,975 1740,992"],
        sentiers=["410,820 470,740 560,700 572,668", "770,1020 850,1040 915,1070 935,1130"],
        cretes=["600,790 700,800 800,760 880,740", "900,830 960,800 1060,850 1130,850 1160,780 1200,850 1290,850",
                "940,725 1060,690 1200,740 1400,720 1600,740", "430,830 410,870 470,1000 600,1030 720,1010 730,930",
                "1320,310 1340,420 1320,500", "1050,900 1060,1140", "370,620 360,700 390,780"]),
}

ASPECT, SOUDE, MARGE, PORTEE, DETOUR = 1.5, 1.0, 1.2, 45, 1.02
HORS_PISTE = 1.54  # 1 / ROAD_FACTOR : un sentier de contournement coûte autant que le hors-piste
SORTIE = pathlib.Path(__file__).resolve().parent.parent / "Chillax/Domain/RoadData.lua"


def dist(a, b):
    return math.hypot((a[0] - b[0]) * ASPECT, a[1] - b[1])


def cote(a, b, c):
    return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])


def coupe(a, b, c, d):
    return cote(a, b, c) * cote(a, b, d) < 0 and cote(c, d, a) * cote(c, d, b) < 0


def dedans(p, poly):
    return sum((a[1] > p[1]) != (b[1] > p[1]) and p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0]
               for a, b in zip(poly, poly[1:] + poly[:1])) % 2 == 1


def zone(donnee):
    ox, oy, ex, ey = donnee["repere"]

    def ligne(texte):
        return [(round((float(x) - ox) / ex, 1), round((float(y) - oy) / ey, 1)) for x, y in (p.split(",") for p in texte.split())]

    massifs = [ligne(t) for t in donnee.get("massifs", [])]
    cretes = [ligne(t) for t in donnee.get("cretes", [])]
    murs = [(a, b) for poly in massifs for a, b in zip(poly, poly[1:] + poly[:1])]
    murs += [(a, b) for crete in cretes for a, b in zip(crete, crete[1:])]

    noeuds, aretes = [], {}

    def noeud(p):
        proche = min(range(len(noeuds)), key=lambda i: dist(noeuds[i], p), default=None)
        if proche is not None and dist(noeuds[proche], p) < SOUDE:
            return proche
        noeuds.append(p)
        return len(noeuds) - 1

    for textes, poids in ((donnee["routes"], 1), (donnee.get("sentiers", []), HORS_PISTE)):
        for texte in textes:
            suite = [noeud(p) for p in ligne(texte)]
            for a, b in zip(suite, suite[1:]):
                if a != b:
                    aretes[min(a, b), max(a, b)] = poids
    # Un nœud posé sur un tronçon le coupe en deux : c'est un carrefour.
    for i, p in enumerate(noeuds):
        for (a, b), poids in list(aretes.items()):
            if i in (a, b):
                continue
            A, B = noeuds[a], noeuds[b]
            vx, vy = (B[0] - A[0]) * ASPECT, B[1] - A[1]
            t = ((p[0] - A[0]) * ASPECT * vx + (p[1] - A[1]) * vy) / (vx * vx + vy * vy)
            if 0 < t < 1 and dist(p, (A[0] + (B[0] - A[0]) * t, A[1] + (B[1] - A[1]) * t)) < SOUDE:
                del aretes[a, b]
                aretes[min(a, i), max(a, i)] = aretes[min(i, b), max(i, b)] = poids
    routiers = len(noeuds)

    # Coins des obstacles, écartés de MARGE : de quoi en faire le tour.
    def coins(points, ferme):
        for i, p in enumerate(points):
            avant = points[i - 1] if i or ferme else None
            apres = points[(i + 1) % len(points)] if i + 1 < len(points) or ferme else None
            dirs = []
            for autre in (avant, apres):
                if autre:
                    d = dist(p, autre)
                    dirs.append(((p[0] - autre[0]) * ASPECT / d, (p[1] - autre[1]) / d))
            sx, sy = sum(d[0] for d in dirs), sum(d[1] for d in dirs)
            n = math.hypot(sx, sy)
            if n < 0.15:
                continue
            yield (round(p[0] + sx / n * MARGE / ASPECT, 1), round(p[1] + sy / n * MARGE, 1))

    for points, ferme in [(m, True) for m in massifs] + [(c, False) for c in cretes]:
        for p in coins(points, ferme):
            if not any(dedans(p, m) for m in massifs) and all(dist(p, q) >= SOUDE for q in noeuds):
                noeuds.append(p)

    libre = lambda a, b: not any(coupe(a, b, c, d) for c, d in murs)
    if len(noeuds) > routiers:
        paires = sorted((dist(noeuds[i], noeuds[j]), i, j) for j in range(routiers, len(noeuds)) for i in range(j)
                        if dist(noeuds[i], noeuds[j]) < PORTEE and libre(noeuds[i], noeuds[j]))
        voisins = {i: {} for i in range(len(noeuds))}
        for (a, b) in aretes:
            voisins[a][b] = voisins[b][a] = dist(noeuds[a], noeuds[b])
        for d, i, j in paires:  # n'ajoute un sentier que s'il raccourcit vraiment ce qui existe déjà
            couts, faits = {i: 0}, set()
            while True:
                reste = [(c, n) for n, c in couts.items() if n not in faits and c <= d * DETOUR]
                if not reste or min(reste)[1] == j:
                    break
                c, n = min(reste)
                faits.add(n)
                for v, l in voisins[n].items():
                    couts[v] = min(couts.get(v, 1e9), c + l)
            if couts.get(j, 1e9) > d * DETOUR:
                voisins[i][j] = voisins[j][i] = d
                aretes[i, j] = HORS_PISTE
    # Deux réseaux séparés se relient par leurs points les plus proches qui se voient.
    while True:
        groupe = list(range(len(noeuds)))
        for _ in noeuds:
            for a, b in aretes:
                groupe[a] = groupe[b] = min(groupe[a], groupe[b])
        lien = min(((dist(noeuds[i], noeuds[j]), i, j) for j in range(len(noeuds)) for i in range(j)
                    if groupe[i] != groupe[j] and libre(noeuds[i], noeuds[j])), default=None)
        if not lien or lien[0] > PORTEE:
            break
        aretes[lien[1], lien[2]] = HORS_PISTE
    return noeuds, aretes, murs, routiers


def lua():
    out = ["-- Généré par tools/routes_carte.py : ne pas modifier à la main.",
           "-- Routes, sentiers de contournement et obstacles relevés sur les cartes dessinées du jeu (0-100).",
           "--   nodes { x, y }   edges { i, j [, poids] }   blocks { x1, y1, x2, y2 }",
           "", "local _, ns = ...", "", "ns.ROADS = {"]

    def bloc(nom, elements):
        out.append(f"        {nom} = {{")
        ligne = "           "
        for e in elements:
            if len(ligne) + len(e) > 118:
                out.append(ligne)
                ligne = "           "
            ligne += " " + e + ","
        if ligne.strip():
            out.append(ligne)
        out.append("        },")

    for carte, donnee in sorted(ZONES.items()):
        noeuds, aretes, murs, _ = zone(donnee)
        out.append(f"    [{carte}] = {{ -- {donnee['nom']}")
        bloc("nodes", [f"{{ {x:g}, {y:g} }}" for x, y in noeuds])
        bloc("edges", [f"{{ {a + 1}, {b + 1}{'' if p == 1 else f', {p}'} }}" for (a, b), p in sorted(aretes.items(), key=lambda e: (e[1], e[0]))])
        if murs:
            bloc("blocks", [f"{{ {a[0]:g}, {a[1]:g}, {b[0]:g}, {b[1]:g} }}" for a, b in murs])
        out.append("    },")
    return "\n".join(out + ["}", ""])


if __name__ == "__main__":
    texte = lua()
    if "--check" in sys.argv:
        if not SORTIE.exists() or SORTIE.read_text(encoding="utf-8") != texte:
            sys.exit("RoadData.lua n'est pas à jour : relancer tools/routes_carte.py")
        print("RoadData.lua à jour")
    else:
        SORTIE.write_text(texte, encoding="utf-8")
        for carte, donnee in sorted(ZONES.items()):
            n, a, m, r = zone(donnee)
            print(carte, donnee["nom"], f"{r} nœuds de route, {len(n) - r} de contournement, {len(a)} liaisons, {len(m)} murs")
