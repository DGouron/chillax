import type { CharacterState, Locale, Phase, PlanData } from "../types";
import { bestReward, scoreReward } from "./gearAdvisor";

export interface DirectorCandidate {
  id: string;
  phase: Phase;
  isAlternative: boolean;
  pinned: boolean;
  score: number;
  reasons: string[];
  summary: string;
}

export interface DirectorResult {
  primary: DirectorCandidate | null;
  alternatives: DirectorCandidate[];
  pinned: string | null;
}

function phaseFit(phase: Phase, level: number): { fit: "ok" | "tot" | "depassee"; gap: number } {
  if (!phase.range) return { fit: "ok", gap: 0 };
  const [lo, hi] = phase.range;
  const late = phase.rapide ? 2 : 4;
  if (level < lo - 2) return { fit: "tot", gap: lo - level };
  if (level > hi + late) return { fit: "depassee", gap: level - hi };
  return { fit: "ok", gap: 0 };
}

function isPhaseDone(phase: Phase, char: CharacterState, completed: Set<number>): boolean {
  if (!phase.steps.length) return false;
  return phase.steps.every((s) => {
    const manual = char.etapes[s.id];
    if (manual) return manual.done;
    return Boolean(s.quests?.length && s.quests.every((q) => completed.has(q)));
  });
}

export function directCharacter(plan: PlanData, char: CharacterState, locale: Locale): DirectorResult {
  const completed = new Set(char.completed);
  const fastOn = Boolean(char.rapide?.on);
  const level = char.level || 1;
  const zoneLower = (char.zone ?? "").toLowerCase();
  const pinnedId = char.pin ?? null;
  const style = {
    xp: char.style?.xp ?? (fastOn ? 1.3 : 1.0),
    gear: char.style?.gear ?? 1.0,
    dungeon: char.style?.dungeon ?? 1.0,
    professions: char.style?.professions ?? 1.0,
  };

  const pool: { phase: Phase; isAlternative: boolean }[] = [];
  const seen = new Set<string>();
  const push = (phase: Phase, isAlternative: boolean) => {
    if (seen.has(phase.id)) return;
    if (phase.classe && phase.classe !== char.class) return;
    if (phase.faction && char.faction && phase.faction !== char.faction) return;
    seen.add(phase.id);
    pool.push({ phase, isAlternative });
  };

  if (fastOn && plan.rapide?.length) {
    plan.rapide.forEach((p) => push(p, false));
    plan.phases.filter((p) => p.cote).forEach((p) => push(p, false));
  } else {
    plan.phases.forEach((p) => push(p, false));
    (plan.alternatives ?? []).forEach((a) => push(a, true));
  }

  const hasMining = char.skills.some((s) => s.name === "Minage" && s.rank < 300);
  const inGroup = Boolean(char.inGroup);
  const flights = (char.flights ?? []).map((f) => f.toLowerCase());
  const candidates: DirectorCandidate[] = [];

  for (const { phase, isAlternative } of pool) {
    if (isPhaseDone(phase, char, completed)) continue;
    const { fit, gap } = phaseFit(phase, level);
    const isPinned = pinnedId === phase.id;
    const here = Boolean(zoneLower && (phase.zone?.toLowerCase().includes(zoneLower) || phase.title.toLowerCase().includes(zoneLower)));
    if (!isPinned && !here && (fit === "depassee" || (fit === "tot" && gap > 3))) continue;

    let score = 0;
    const reasons: string[] = [];

    if (isPinned) {
      score += 500;
      reasons.push(locale === "en" ? "pinned by you" : "épinglé par toi");
    }
    if (here) {
      score += 55;
      reasons.push(locale === "en" ? "already in this zone" : "tu es déjà dans la zone");
    }
    if (fit === "ok") {
      const mid = phase.range ? (phase.range[0] + phase.range[1]) / 2 : level;
      const closeness = Math.max(0, 10 - Math.abs(level - mid));
      score += (32 + closeness) * style.xp;
      if (!here) {
        reasons.push(
          locale === "en"
            ? `ideal level range (${phase.when ?? `lvl ${level}`})`
            : `tranche idéale (${phase.when ?? `niv. ${level}`})`
        );
      }
    } else if (fit === "tot") {
      score -= gap * 18;
    } else {
      score -= 45;
    }

    const best = bestReward(phase.recompenses, char);
    const gearScore = best ? scoreReward(best, char) : 0;
    if (best && gearScore > 0) {
      score += Math.min(gearScore * 0.7, 55) * style.gear * (phase.cote === "groupe" ? style.dungeon : 1);
      reasons.push(locale === "en" ? `upgrade: ${best.nom}` : `upgrade : ${best.nom}`);
    } else if (phase.cote === "groupe" && !inGroup && !isPinned) {
      score -= 14;
    }

    if (inGroup && phase.cote === "groupe" && fit === "ok") {
      score += 160 * style.dungeon;
      reasons.push(locale === "en" ? "in party — dungeon priority" : "en groupe — donjon prioritaire");
    }

    if (flights.length > 0 && phase.zone) {
      const z = phase.zone.toLowerCase();
      if (flights.some((f) => z.includes(f) || f.includes(z))) {
        score += 22;
        reasons.push(locale === "en" ? "flight path unlocked" : "vol déjà débloqué");
      }
    }

    if (hasMining && !phase.cote && phase.zone && /paluns|pénombre|hautebrande|alterac|arathi|tanaris|un'goro/i.test(phase.zone)) {
      score += 16 * style.professions;
      reasons.push(locale === "en" ? "great mining nodes" : "bons filons de Minage");
    }

    if (reasons.length === 0) reasons.push(phase.when ?? (locale === "en" ? "available" : "disponible"));

    candidates.push({
      id: phase.id,
      phase,
      isAlternative,
      pinned: isPinned,
      score: Math.round(score),
      reasons,
      summary: reasons.join(" · "),
    });
  }

  candidates.sort((a, b) => (b.score !== a.score ? b.score - a.score : a.id.localeCompare(b.id)));
  return {
    primary: candidates[0] ?? null,
    alternatives: candidates.slice(1, 4),
    pinned: pinnedId,
  };
}
