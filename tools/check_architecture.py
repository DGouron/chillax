#!/usr/bin/env python3
"""Garde-fous d'architecture de l'addon, sans dépendance externe.

1. Chaque fichier Lua est dans Chillax.toc, et chaque ligne du .toc existe.
2. Chaque ns.X, ns.Store.X et UI.X utilisé est défini quelque part : une faute de frappe
   derrière un « if ns.X then » ne lève jamais d'erreur en jeu.
3. Core, Adapters, Domain et Sync n'utilisent rien de ce que UI définit.
4. Pas de « local a, b = f and f() » : Lua ne garde que la première valeur.

KNOWN liste les écarts déjà présents : la liste ne doit que raccourcir.
"""
import re
import sys
from pathlib import Path

ADDON = Path(__file__).resolve().parent.parent / "Chillax"

KNOWN = {
    "undefined": {"ns.SetManualState"},
    "layer": {"ns.C", "ns.OpenTab"},
    "truncated": {"NextTalent", "NextTrainerLevel", "ResolvePlace", "ScanAHUpgrades", "UpdateTargetMacro"},
}

NAME = r"\b(ns\.Store\.\w+|ns\.\w+|UI\.\w+)"
TARGET = r"[\w.\[\]\"]+"
ASSIGNMENT = re.compile(rf"^\s*({TARGET}(?:\s*,\s*{TARGET})*)\s*=(?!=)")
TRUNCATED = re.compile(r"\w+\s*,\s*\w+\s*=\s*ns\.(\w+) and ns\.\1\(.*\)\s*$")


def toc_files():
    lines = (ADDON / "Chillax.toc").read_text(encoding="utf-8").splitlines()
    return {line.strip().replace("\\", "/") for line in lines if line.strip() and not line.startswith("#")}


def code_lines(path):
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        yield number, re.sub(r"--.*$", "", line)


def definitions(line):
    """Noms définis par la ligne : « function ns.X( », « ns.X = », « UI.A, UI.B = »."""
    found = re.findall(r"\bfunction ([\w.]+)", line)
    assignment = ASSIGNMENT.match(line)
    if assignment:
        found += re.split(r"\s*,\s*", assignment.group(1))
    # Dans Store.lua la table s'appelle Store ; ailleurs on y accède par ns.Store.
    return {re.sub(r"^Store\.", "ns.Store.", name) for name in found}


def main():
    errors = []
    on_disk = {str(path.relative_to(ADDON).as_posix()) for path in ADDON.rglob("*.lua")}
    listed = toc_files()
    errors += [f"{name} : absent de Chillax.toc" for name in sorted(on_disk - listed)]
    errors += [f"Chillax.toc : {name} n'existe pas" for name in sorted(listed - on_disk)]

    defined_in, uses = {}, []
    for name in sorted(on_disk - {"Plan.lua"}):
        layer = name.split("/")[0]
        for number, line in code_lines(ADDON / name):
            for symbol in definitions(line):
                defined_in.setdefault(symbol, set()).add(layer)
            uses += [(symbol, layer, f"{name}:{number}") for symbol in re.findall(NAME, line)]
            truncated = TRUNCATED.search(line)
            if truncated and truncated.group(1) not in KNOWN["truncated"]:
                errors.append(f"{name}:{number} : « ns.{truncated.group(1)} and … » ne garde que la première valeur")

    for symbol, layer, where in uses:
        if symbol not in defined_in:
            if symbol not in KNOWN["undefined"]:
                errors.append(f"{where} : {symbol} n'est défini nulle part")
        elif layer != "UI" and defined_in[symbol] == {"UI"} and symbol not in KNOWN["layer"]:
            errors.append(f"{where} : {layer} utilise {symbol}, défini par UI")

    for error in errors:
        print(error)
    print(f"{len(errors)} écart(s) d'architecture" if errors else "Architecture OK")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
