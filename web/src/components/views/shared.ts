import type { CharacterState, Locale, PlanData, TabKey } from "../../types";

export interface ViewProps {
  tab: TabKey;
  plan: PlanData;
  char: CharacterState;
  allChars: CharacterState[];
  locale: Locale;
  onToggleStep: (stepId: string, done: boolean) => void;
  onSelectChar: (key: string) => void;
  onChangeSpec: (spec: string) => void;
  onToggleFast: (fast: boolean) => void;
  onPinGoal: (id: string | undefined) => void;
  onToggleGuideAlways: (on: boolean) => void;
}

export function stepIsDone(char: CharacterState, completed: Set<number>, step: { id: string; quests?: number[] }) {
  const manual = char.etapes[step.id];
  if (manual) return { done: manual.done, auto: false };
  if (step.quests?.length && step.quests.every((q) => completed.has(q))) {
    return { done: true, auto: true };
  }
  return { done: false, auto: false };
}
