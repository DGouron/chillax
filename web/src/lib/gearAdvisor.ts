import type { CharacterState, RewardItem } from "../types";

export const DEFAULT_SPEC: Record<string, string> = {
  PALADIN: "protection",
  PRIEST: "shadow",
  MAGE: "frost",
  WARRIOR: "arms",
};

export const SPEC_OPTIONS: Record<string, { id: string; label: string }[]> = {
  PALADIN: [
    { id: "protection", label: "Protection" },
    { id: "retribution", label: "Vindicte" },
    { id: "holy", label: "Sacré" },
  ],
  PRIEST: [
    { id: "shadow", label: "Ombre" },
    { id: "holy", label: "Sacré" },
    { id: "discipline", label: "Discipline" },
  ],
  MAGE: [{ id: "frost", label: "Givre" }],
  WARRIOR: [
    { id: "arms", label: "Armes" },
    { id: "protection", label: "Protection" },
  ],
};

const PORT: Record<string, Set<string>> = {
  Bouclier: new Set(["PALADIN", "WARRIOR", "SHAMAN"]),
  Shield: new Set(["PALADIN", "WARRIOR", "SHAMAN"]),
  Arc: new Set(["WARRIOR", "HUNTER", "ROGUE"]),
  Bow: new Set(["WARRIOR", "HUNTER", "ROGUE"]),
};

const ALIAS: Record<string, string> = {
  défense: "defense",
  defense: "defense",
  endurance: "stamina",
  stamina: "stamina",
  bouclier: "shield",
  shield: "shield",
  bloquer: "block",
  block: "block",
  force: "strength",
  strength: "strength",
  agilité: "agility",
  agility: "agility",
  armure: "armor",
  armor: "armor",
  intelligence: "intellect",
  intellect: "intellect",
  esprit: "spirit",
  spirit: "spirit",
  soins: "healing",
  healing: "healing",
  "puissance des sorts": "spell_power",
  "spell power": "spell_power",
  "dégâts des sorts": "spell_power",
  "spell damage": "spell_power",
  "dégâts d'ombre": "shadow_power",
  "shadow damage": "shadow_power",
  "dégâts de feu": "fire_power",
  mp5: "mp5",
};

const WEIGHTS: Record<string, Record<string, Record<string, number>>> = {
  PALADIN: {
    protection: { defense: 3, stamina: 2, shield: 20, strength: 1.5, block: 0.3, agility: 0.5, armor: 0.01 },
    retribution: { strength: 2.5, agility: 1.5, stamina: 1.2, intellect: 0.6, spell_power: 0.6 },
    holy: { intellect: 2, healing: 1.8, mp5: 2.5, spirit: 1.4, stamina: 0.8, shield: 6 },
  },
  PRIEST: {
    shadow: { spell_power: 2.4, shadow_power: 2.6, intellect: 2.0, spirit: 1.8, stamina: 1.0, healing: 0.6, mp5: 1.5 },
    holy: { healing: 2.2, intellect: 2.0, spirit: 2.0, mp5: 2.5, spell_power: 1.0, stamina: 0.8 },
    discipline: { intellect: 2.2, spirit: 2.0, healing: 1.8, spell_power: 1.5, mp5: 2.2, stamina: 1.0 },
  },
  MAGE: {
    frost: { spell_power: 2.3, intellect: 2.0, spirit: 1.2, stamina: 0.9 },
  },
  WARRIOR: {
    arms: { strength: 2.6, agility: 1.4, stamina: 1.5 },
    protection: { defense: 3, stamina: 2.2, shield: 18, strength: 1.5, block: 0.4, agility: 0.8, armor: 0.01 },
  },
};

export function activeSpec(char: CharacterState): string {
  const byClass = WEIGHTS[char.class];
  if (char.spe && byClass && byClass[char.spe]) return char.spe;
  return DEFAULT_SPEC[char.class] ?? "default";
}

export function scoreReward(item: RewardItem, char: CharacterState): number {
  if (item.classe && item.classe !== char.class) return 0;
  if (item.faction && char.faction && item.faction !== char.faction) return 0;
  if (item.type && PORT[item.type] && !PORT[item.type].has(char.class)) return 0;
  const spec = activeSpec(char);
  const w = WEIGHTS[char.class]?.[spec] ?? { stamina: 1, intellect: 1, strength: 1, agility: 1, spell_power: 1 };
  const stats = item.valeurs ?? item.stats ?? {};
  let score = 0;
  for (const [k, v] of Object.entries(stats)) {
    const canon = ALIAS[k.toLowerCase()] ?? k.toLowerCase();
    if (typeof v === "number" && w[canon]) score += w[canon] * v;
  }
  return score;
}

export function bestReward(rewards: RewardItem[] | undefined, char: CharacterState): RewardItem | null {
  if (!rewards?.length) return null;
  let best: RewardItem | null = null;
  let bestScore = 0;
  for (const item of rewards) {
    const s = scoreReward(item, char);
    if (s > bestScore) {
      best = item;
      bestScore = s;
    }
  }
  return best;
}
