import type { CharacterState } from "../types";

const PREFIX = "CHILLAX1:";

function utf8ToBase64(text: string): string {
  const bytes = new TextEncoder().encode(text);
  let binary = "";
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary);
}

function base64ToUtf8(b64: string): string {
  const binary = atob(b64.replace(/\s+/g, ""));
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return new TextDecoder().decode(bytes);
}

export function encodeChillaxState(char: CharacterState): string {
  const payload = {
    v: 1,
    key: char.key,
    name: char.name,
    class: char.class,
    faction: char.faction ?? "Alliance",
    level: char.level,
    zone: char.zone,
    spe: char.spe,
    profil: char.profil ?? "route",
    updatedAt: Math.floor(Date.now() / 1000),
    completed: char.completed,
    skills: char.skills,
    etapes: char.etapes,
    zones: char.zones ?? {},
    rapide: char.rapide,
    // "" permet de signaler explicitement au jeu de désépingler lors du /chill import.
    pin: char.pin ?? "",
    guideAlways: Boolean(char.guideAlways),
    inGroup: Boolean(char.inGroup),
    flights: char.flights,
    style: char.style,
  };
  return PREFIX + utf8ToBase64(JSON.stringify(payload));
}

export function decodeChillaxState(raw: string): CharacterState {
  const trimmed = raw.trim();
  if (!trimmed.startsWith(PREFIX)) {
    throw new Error("Format non reconnu (attendu CHILLAX1:...).");
  }
  const json = base64ToUtf8(trimmed.slice(PREFIX.length));
  const data = JSON.parse(json) as Partial<CharacterState>;
  if (!data || data.v !== 1) {
    throw new Error("Version de schéma non supportée.");
  }
  return {
    v: 1,
    key: data.key || `${data.name || "Aventurier"}-Realm`,
    name: data.name || "Aventurier",
    class: data.class || "PALADIN",
    faction: data.faction || "Alliance",
    level: typeof data.level === "number" ? data.level : 1,
    zone: data.zone,
    spe: data.spe,
    profil: data.profil || "route",
    updatedAt: typeof data.updatedAt === "number" ? data.updatedAt : Math.floor(Date.now() / 1000),
    completed: Array.isArray(data.completed) ? data.completed : [],
    skills: Array.isArray(data.skills) ? data.skills : [],
    etapes: data.etapes && typeof data.etapes === "object" ? data.etapes : {},
    zones: data.zones && typeof data.zones === "object" ? data.zones : {},
    rapide: data.rapide,
    pin: typeof data.pin === "string" && data.pin.length > 0 ? data.pin : undefined,
    guideAlways: typeof data.guideAlways === "boolean" ? data.guideAlways : undefined,
    inGroup: typeof data.inGroup === "boolean" ? data.inGroup : undefined,
    flights: Array.isArray(data.flights) ? data.flights.filter((f): f is string => typeof f === "string") : undefined,
    style: data.style && typeof data.style === "object" ? data.style : undefined,
  };
}
