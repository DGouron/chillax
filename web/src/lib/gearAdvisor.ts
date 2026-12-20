import type { CharacterState, Locale, RewardItem } from "../types";
import { SPEC_WEIGHTS } from "../data/specWeights";

export const DEFAULT_SPEC: Record<string, string> = SPEC_WEIGHTS.defaultSpec;

export function specOptionsFor(className: string, locale: Locale = "fr"): { id: string; label: string }[] {
  const byClass = SPEC_WEIGHTS.weights[className];
  if (!byClass) return [];
  return Object.keys(byClass).map((id) => ({
    id,
    label: SPEC_WEIGHTS.specLabels[id]?.[locale] ?? id,
  }));
}

export const SPEC_OPTIONS: Record<string, { id: string; label: string }[]> = Object.fromEntries(
  Object.keys(SPEC_WEIGHTS.weights).map((cls) => [cls, specOptionsFor(cls, "fr")])
);

const PORT: Record<string, Set<string>> = Object.fromEntries(
  Object.entries(SPEC_WEIGHTS.gearPort).map(([type, classes]) => [type, new Set(classes)])
);

const ALIAS = SPEC_WEIGHTS.statAliases;
const WEIGHTS = SPEC_WEIGHTS.weights;

export function specLabel(specId: string, locale: Locale = "fr"): string {
  return SPEC_WEIGHTS.specLabels[specId]?.[locale] ?? specId;
}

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
