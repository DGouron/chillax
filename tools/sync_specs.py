#!/usr/bin/env python3
"""Génère Chillax/Domain/SpecWeights.lua et web/src/data/specWeights.ts
à partir de la source unique data/specs/weights.json.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "data" / "specs" / "weights.json"
OUT_LUA = ROOT / "Chillax" / "Domain" / "SpecWeights.lua"
OUT_TS = ROOT / "web" / "src" / "data" / "specWeights.ts"


def lua_str(value: str) -> str:
    escaped = value.replace("\\", "\\\\").replace('"', '\\"')
    return f'"{escaped}"'


def lua_key(key: str) -> str:
    if key.isidentifier() and key.isascii() and key not in {"and", "or", "not", "end", "local", "function", "then", "do"}:
        return key
    return f"[{lua_str(key)}]"


def lua_num(value: float | int) -> str:
    if isinstance(value, int):
        return str(value)
    text = f"{value:.4f}".rstrip("0").rstrip(".")
    return text or "0"


def render_lua(data: dict) -> str:
    lines = [
        "-- FICHIER GÉNÉRÉ par tools/sync_specs.py depuis data/specs/weights.json.",
        "-- Ne pas éditer à la main : modifier data/specs/weights.json puis relancer tools/sync_specs.py.",
        "",
        "local _, ns = ...",
        "",
        "ns.GEAR_PORT = {",
    ]
    for gear_type, classes in data["gearPort"].items():
        entries = ", ".join(f"{c} = true" for c in classes)
        lines.append(f"    {lua_key(gear_type)} = {{ {entries} }},")
    lines.append("}")
    lines.append("")

    lines.append("ns.GEAR_STAT_ALIAS = {")
    for alias, canon in data["statAliases"].items():
        lines.append(f"    {lua_key(alias)} = {lua_str(canon)},")
    lines.append("}")
    lines.append("")

    lines.append("ns.GEAR_DEFAULT_SPEC = {")
    for cls, spec in data["defaultSpec"].items():
        lines.append(f"    {lua_key(cls)} = {lua_str(spec)},")
    lines.append("}")
    lines.append("")

    lines.append("ns.GEAR_SPEC_LABEL = {")
    for spec, labels in data["specLabels"].items():
        lines.append(f"    {lua_key(spec)} = {lua_str(labels['fr'])},")
    lines.append("}")
    lines.append("")

    lines.append("ns.GEAR_SPEC_LABEL_EN = {")
    for spec, labels in data["specLabels"].items():
        lines.append(f"    {lua_key(spec)} = {lua_str(labels['en'])},")
    lines.append("}")
    lines.append("")

    lines.append("ns.GEAR_SPEC_ALIAS = {")
    for alias, spec in data["specAliases"].items():
        lines.append(f"    {lua_key(alias)} = {lua_str(spec)},")
    lines.append("}")
    lines.append("")

    lines.append("ns.STAT_WEIGHTS = {")
    for cls, specs in data["weights"].items():
        lines.append(f"    {lua_key(cls)} = {{")
        for spec, weights in specs.items():
            entries = ", ".join(f"{lua_key(k)} = {lua_num(v)}" for k, v in weights.items())
            lines.append(f"        {lua_key(spec)} = {{ {entries} }},")
        lines.append("    },")
    lines.append("}")
    lines.append("")
    return "\n".join(lines)


def render_ts(data: dict) -> str:
    payload = {
        "defaultSpec": data["defaultSpec"],
        "specLabels": data["specLabels"],
        "specAliases": data["specAliases"],
        "gearPort": data["gearPort"],
        "statAliases": data["statAliases"],
        "weights": data["weights"],
    }
    return (
        "// FICHIER GÉNÉRÉ par tools/sync_specs.py depuis data/specs/weights.json.\n"
        "// Ne pas éditer à la main : modifier data/specs/weights.json puis relancer tools/sync_specs.py.\n\n"
        "export interface SpecWeightsData {\n"
        "  defaultSpec: Record<string, string>;\n"
        "  specLabels: Record<string, { fr: string; en: string }>;\n"
        "  specAliases: Record<string, string>;\n"
        "  gearPort: Record<string, string[]>;\n"
        "  statAliases: Record<string, string>;\n"
        "  weights: Record<string, Record<string, Record<string, number>>>;\n"
        "}\n\n"
        f"export const SPEC_WEIGHTS: SpecWeightsData = {json.dumps(payload, ensure_ascii=False, indent=2)};\n"
    )


def main() -> int:
    data = json.loads(SRC.read_text(encoding="utf-8"))
    lua_text = render_lua(data)
    ts_text = render_ts(data)

    if "--check" in sys.argv:
        ok = True
        if not OUT_LUA.exists() or OUT_LUA.read_text(encoding="utf-8") != lua_text:
            print(f"Désynchronisé : {OUT_LUA.relative_to(ROOT)}", file=sys.stderr)
            ok = False
        if not OUT_TS.exists() or OUT_TS.read_text(encoding="utf-8") != ts_text:
            print(f"Désynchronisé : {OUT_TS.relative_to(ROOT)}", file=sys.stderr)
            ok = False
        return 0 if ok else 1

    OUT_LUA.parent.mkdir(parents=True, exist_ok=True)
    OUT_LUA.write_text(lua_text, encoding="utf-8")
    OUT_TS.parent.mkdir(parents=True, exist_ok=True)
    OUT_TS.write_text(ts_text, encoding="utf-8")
    print(f"Généré : {OUT_LUA.relative_to(ROOT)} et {OUT_TS.relative_to(ROOT)} ({len(data['weights'])} classes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
