export type Locale = "fr" | "en";
export type TabKey = "route" | "metiers" | "sac" | "decouvertes" | "livres" | "quetes" | "stats" | "persos";

export interface StepState {
  done: boolean;
  at: number;
}

export interface Place {
  nom?: string;
  zone?: string;
  map?: number;
  x?: number;
  y?: number;
  npc?: number;
}

export interface RewardItem {
  id?: number;
  nom: string;
  type?: string;
  slot?: string;
  classe?: string;
  faction?: string;
  source?: string;
  stats?: Record<string, number>;
  valeurs?: Record<string, number>;
}

export interface RouteStep {
  id: string;
  label: string;
  detail?: string;
  option?: boolean;
  classe?: string;
  faction?: string;
  metier?: string;
  quests?: number[];
  ou?: Place[];
  recompenses?: RewardItem[];
}

export interface Phase {
  id: string;
  title: string;
  when?: string;
  range?: [number, number];
  zone?: string;
  faction?: string;
  classe?: string;
  cote?: string;
  rapide?: boolean;
  remplace?: string | string[];
  court?: string;
  why?: string;
  trajet?: string;
  maps?: number[];
  steps: RouteStep[];
  recompenses?: RewardItem[];
}

export interface RecipeCompo {
  id?: number;
  nom: string;
  qte: number;
}

export interface ProfessionStep {
  id: string;
  label: string;
  type?: string;
  de?: number;
  a?: number;
  max?: number;
  requis?: number;
  level?: number;
  gold?: number;
  zone?: string;
  recette?: { nom: string; fois?: number; stock?: boolean; compos?: RecipeCompo[] };
  ou?: Place[];
}

export interface Objectif {
  id: string;
  titre: string;
  skill?: string;
  cible?: number;
  pourquoi?: string;
  classe?: string;
  paliers: ProfessionStep[];
}

export interface Decouverte {
  id: string;
  zone: string;
  type?: string;
  titre?: string;
  indice: string;
  lieu?: string;
  map?: number;
  x?: number;
  y?: number;
}

export interface BookItem {
  quete: number;
  nom?: string;
  titre?: string;
  niveau?: number;
  xp?: number;
  zone?: string;
  lieux?: Place[];
  ou?: Place[];
  pnj?: string;
}

export interface BookTier {
  livres: number;
  quete?: number;
  label?: string;
  recompenses?: RewardItem[];
}

export interface BooksData {
  livres?: BookItem[];
  paliers?: BookTier[];
  source?: string;
}

export interface QuestChain {
  title: string;
  nodes: [number, string][];
}

export interface PlanData {
  phases: Phase[];
  alternatives?: Phase[];
  rapide?: Phase[];
  objectifs?: Objectif[];
  decouvertes?: Decouverte[];
  livres?: BooksData;
  chains?: QuestChain[];
  talentOrder?: Record<string, string>;
  talentOrders?: Record<string, Record<string, Record<string, string>>>;
  talentClasse?: string;
}

export interface SkillEntry {
  name: string;
  rank: number;
  max: number;
}

export interface CharacterState {
  v?: number;
  key: string;
  name: string;
  class: string;
  faction?: string;
  level: number;
  zone?: string;
  spe?: string;
  profil?: string;
  updatedAt: number;
  completed: number[];
  skills: SkillEntry[];
  etapes: Record<string, StepState>;
  zones?: Record<string, string>;
  rapide?: { on?: boolean; cible?: number };
  pin?: string;
  guideAlways?: boolean;
  inGroup?: boolean;
  flights?: string[];
  style?: Record<string, number>;
  playedTotal?: number;
  xp?: number;
  xpMax?: number;
  money?: number;
}
