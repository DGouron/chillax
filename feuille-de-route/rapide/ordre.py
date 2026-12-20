"""Ordre des hubs d'une zone rapide : le trajet le plus court, sans sauter de niveau.

Chaque hub garde son identifiant (`r-<zone>-N`, N = rang par niveau, historique) : seul l'ordre de la
liste change. Les cases cochées des persos, le hub en cours et les étapes de trajet (`etape`) restent donc
attachés au bon hub, sans migration.

Règle : le premier hub (le plus bas, la ville d'arrivée) reste en tête. Ensuite, un hub n'est jouable que
si sa quête la plus basse dépasse d'au plus FENETRE le plus bas des hubs restants ; parmi les ordres
permis, on garde le trajet le plus court (positions `ou`, en % de la carte, largeur × ASPECT ; changer de
carte coûte AUTRE_CARTE). Ordre exact par programmation dynamique sur les sous-ensembles (Held-Karp,
une zone a au plus une douzaine de hubs) ; au-delà de MAX_EXACT hubs, le plus proche d'abord.

  python3 -I ordre.py <repo>          # réordonne plan.rapide dans feuille-de-route/plan.json
  python3 -I ordre.py <repo> --voir   # montre seulement ce qui changerait
"""
import json
import math
import sys
from pathlib import Path

ASPECT = 1.5      # largeur / hauteur d'une carte de zone
FENETRE = 1       # un hub peut passer devant un autre si sa quête la plus basse a au plus 1 niveau de plus
AUTRE_CARTE = 150  # changer de carte (tunnel, autre zone de la phase) : plus loin que traverser une carte
MAX_EXACT = 14


def position(step):
    ou = (step.get("ou") or [None])[0]
    if ou and ou.get("map") and ou.get("x") is not None and ou.get("y") is not None:
        return ou["map"], ou["x"], ou["y"]
    return None


def niveau(step):
    return min(step.get("niveaux") or [0])


def distance(a, b):
    if not a or not b:
        return 0.0
    if a[0] != b[0]:
        return float(AUTRE_CARTE)
    return math.hypot((a[1] - b[1]) * ASPECT, a[2] - b[2])


def longueur(steps):
    return sum(distance(position(a), position(b)) for a, b in zip(steps, steps[1:]))


def _permis(levels, restants):
    bas = min(levels[k] for k in restants)
    return [k for k in restants if levels[k] <= bas + FENETRE]


def _exact(steps):
    n = len(steps)
    levels = [niveau(s) for s in steps]
    points = [position(s) for s in steps]
    gap = [[distance(points[i], points[j]) for j in range(n)] for i in range(n)]
    full = (1 << n) - 1
    best = {(1, 0): (0.0, None)}
    for done in range(1, full + 1):
        if not done & 1:
            continue
        restants = [k for k in range(n) if not done >> k & 1]
        if not restants:
            continue
        permis = _permis(levels, restants)
        for last in range(n):
            here = best.get((done, last))
            if here is None:
                continue
            for k in permis:
                key = (done | 1 << k, k)
                cost = here[0] + gap[last][k]
                if key not in best or cost < best[key][0] - 1e-9:
                    best[key] = (cost, last)
    ends = [(best[(full, j)][0], j) for j in range(n) if (full, j) in best]
    _, last = min(ends)
    order, done = [], full
    while last is not None:
        order.append(last)
        previous = best[(done, last)][1]
        done &= ~(1 << last)
        last = previous
    return [steps[i] for i in reversed(order)]


def _proche(steps):
    levels = [niveau(s) for s in steps]
    restants = list(range(1, len(steps)))
    order, here = [0], position(steps[0])
    while restants:
        k = min(_permis(levels, restants), key=lambda i: (distance(here, position(steps[i])), i))
        restants.remove(k)
        order.append(k)
        here = position(steps[k]) or here
    return [steps[i] for i in order]


def ordonner(steps):
    """Les hubs d'une phase dans l'ordre du trajet le plus court permis ; le premier ne bouge pas."""
    steps = list(steps)
    if len(steps) < 3:
        return steps
    ordered = _exact(steps) if len(steps) <= MAX_EXACT else _proche(steps)
    # Garde-fous : mêmes hubs, même tête, jamais plus long que l'ordre d'origine.
    assert sorted(id(s) for s in ordered) == sorted(id(s) for s in steps)
    assert ordered[0] is steps[0]
    return ordered if longueur(ordered) < longueur(steps) - 1e-9 else steps


def main():
    repo = Path(sys.argv[1]).resolve()
    voir = "--voir" in sys.argv[2:]
    path = repo / "feuille-de-route/plan.json"
    plan = json.loads(path.read_text(encoding="utf-8"))
    avant = apres = 0.0
    for phase in plan.get("rapide", []):
        steps = phase.get("steps", [])
        ordered = ordonner(steps)
        a, b = longueur(steps), longueur(ordered)
        avant, apres = avant + a, apres + b
        if ordered != steps:
            print(f"{phase['id']:<16} trajet {a:5.0f} -> {b:5.0f}   "
                  + " > ".join(f"{s['id'].rsplit('-', 1)[-1]}({niveau(s)})" for s in ordered))
            phase["steps"] = ordered
    print(f"total {avant:.0f} -> {apres:.0f} ({(apres - avant) / avant * 100:+.0f} %)")
    if not voir:
        path.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print("plan.json réordonné (identifiants inchangés).")


if __name__ == "__main__":
    main()
