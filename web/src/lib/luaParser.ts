import type { CharacterState, StepState } from "../types";

type LuaVal = string | number | boolean | null | LuaVal[] | { [k: string]: LuaVal };

const TOKEN_RE = /--[^\n]*|"(?:\\.|[^"\\])*"|\[|\]|\{|\}|=|,|-?\d+\.?\d*(?:[eE][-+]?\d+)?|[A-Za-z_][A-Za-z0-9_]*/g;

function parseLuaAssignments(text: string): Record<string, LuaVal> {
  const rawTokens = text.match(TOKEN_RE) ?? [];
  const tokens = rawTokens.filter((t) => !t.startsWith("--"));
  let pos = 0;

  function parseString(tok: string): string {
    return tok
      .slice(1, -1)
      .replace(/\\n/g, "\n")
      .replace(/\\r/g, "\r")
      .replace(/\\t/g, "\t")
      .replace(/\\"/g, '"')
      .replace(/\\\\/g, "\\");
  }

  function parseValue(): LuaVal {
    const tok = tokens[pos++];
    if (tok === "{") return parseTable();
    if (tok?.startsWith('"')) return parseString(tok);
    if (tok === "true") return true;
    if (tok === "false") return false;
    if (tok === "nil") return null;
    return tok && /[.eE]/.test(tok) ? parseFloat(tok) : parseInt(tok ?? "0", 10);
  }

  function parseTable(): LuaVal {
    const obj: Record<string, LuaVal> = {};
    const arr: LuaVal[] = [];
    let hasObjectKeys = false;
    while (pos < tokens.length && tokens[pos] !== "}") {
      if (tokens[pos] === "[") {
        hasObjectKeys = true;
        pos++;
        const k = String(parseValue());
        pos += 2; // ] =
        obj[k] = parseValue();
      } else {
        arr.push(parseValue());
      }
      if (tokens[pos] === ",") pos++;
    }
    pos++; // }
    if (!hasObjectKeys) return arr;
    arr.forEach((v, idx) => {
      obj[String(idx + 1)] = v;
    });
    return obj;
  }

  const out: Record<string, LuaVal> = {};
  while (pos < tokens.length) {
    const name = tokens[pos++];
    pos++; // =
    out[name] = parseValue();
  }
  return out;
}

function asArray<T>(val: LuaVal | undefined): T[] {
  if (Array.isArray(val)) return val as T[];
  if (val && typeof val === "object") {
    return Object.keys(val)
      .sort((a, b) => Number(a) - Number(b))
      .map((k) => val[k] as T);
  }
  return [];
}

/** Parse un fichier SavedVariables Chillax.lua localement (aucun envoi réseau). */
export function parseChillaxSavedVariables(luaSource: string): CharacterState[] {
  const vars = parseLuaAssignments(luaSource);
  const db = vars.ChillaxDB as Record<string, LuaVal> | undefined;
  if (!db || typeof db !== "object") {
    throw new Error("Table ChillaxDB introuvable dans ce fichier.");
  }
  const chars = (db.chars as Record<string, Record<string, LuaVal>> | undefined) ?? {};
  const persoMap = (db.perso as Record<string, Record<string, LuaVal>> | undefined) ?? {};
  const result: CharacterState[] = [];

  for (const [key, ch] of Object.entries(chars)) {
    if (!ch || typeof ch !== "object") continue;
    const perso = persoMap[key] ?? {};
    const rawEtapes = (perso.etapes as Record<string, Record<string, LuaVal>> | undefined) ?? {};
    const etapes: Record<string, StepState> = {};
    for (const [sid, st] of Object.entries(rawEtapes)) {
      if (st && typeof st === "object") {
        etapes[sid] = { done: Boolean(st.done), at: Number(st.at ?? 0) };
      }
    }
    const rawSkills = asArray<Record<string, LuaVal>>(ch.skills);
    const played = ch.played as Record<string, LuaVal> | undefined;
    result.push({
      v: 1,
      key,
      name: String(ch.name ?? key.split("-")[0] ?? "Aventurier"),
      class: String(ch.class ?? "PALADIN"),
      faction: String(ch.faction ?? "Alliance"),
      level: Number(ch.level ?? 1),
      zone: typeof ch.zone === "string" ? ch.zone : undefined,
      spe: typeof perso.spe === "string" ? perso.spe : undefined,
      profil: typeof perso.profil === "string" ? perso.profil : "route",
      updatedAt: Number(ch.updatedAt ?? Math.floor(Date.now() / 1000)),
      completed: asArray<number>(ch.completed).map(Number),
      skills: rawSkills
        .filter((s) => s && typeof s.name === "string")
        .map((s) => ({ name: String(s.name), rank: Number(s.rank ?? 0), max: Number(s.max ?? 75) })),
      etapes,
      zones: (perso.zones as Record<string, string> | undefined) ?? {},
      rapide: perso.rapide as { on?: boolean; cible?: number } | undefined,
      playedTotal: played ? Number(played.total ?? 0) : undefined,
      xp: typeof ch.xp === "number" ? ch.xp : undefined,
      xpMax: typeof ch.xpMax === "number" ? ch.xpMax : undefined,
      money: typeof ch.money === "number" ? ch.money : undefined,
    });
  }

  if (result.length === 0) {
    throw new Error("Aucun personnage trouvé dans ChillaxDB.chars.");
  }
  return result.sort((a, b) => b.updatedAt - a.updatedAt);
}
