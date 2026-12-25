import type { Mode } from '../catalog.js';
import type { Stroke } from '../drawing.js';

export type Mood = 'neutre' | 'moqueur' | 'choque' | 'fier' | 'colere';

interface Base {
  title: string;
  intro: string;
  waitLines: string[];
}
export interface QuizQuestion {
  question: string;
  choices: string[];
  answerIndex: number;
  anecdote: string;
}
export type RoundContent =
  | (Base & { mode: 'punchline'; prompt: string; constraint: string | null })
  | (Base & { mode: 'who'; question: string })
  | (Base & { mode: 'draw'; subject: string })
  | (Base & { mode: 'debate'; motion: string; sideA: string; sideB: string })
  | (Base & { mode: 'bluff'; question: string; truth: string; decoys: string[]; explanation: string })
  | (Base & { mode: 'quiz'; questions: QuizQuestion[] });

/** Texte court qui résume la manche, pour ne jamais la reproposer. */
export function roundKey(r: RoundContent): string {
  switch (r.mode) {
    case 'punchline': return r.prompt;
    case 'who': return r.question;
    case 'draw': return r.subject;
    case 'debate': return r.motion;
    case 'bluff': return r.question;
    case 'quiz': return r.questions.map((q) => q.question).join(' | ');
  }
}

export interface PlayerRef {
  id: string;
  name: string;
  score: number;
}

export interface ShowContext {
  hostId: string;
  packId: string;
  players: PlayerRef[];
  roundIndex: number;
  roundTotal: number;
  /** Meilleurs moments de la soirée, pour les gags récurrents. */
  memory: string[];
  /** Manches déjà vues par ce groupe. */
  avoid: string[];
  /** Ingrédients tirés au hasard : deux parties ne partent jamais du même point. */
  seeds: string[];
}

export interface Entry {
  playerId: string;
  text?: string;
  strokes?: Stroke[];
  side?: 'A' | 'B';
  votes?: number;
}

export type JudgeInput =
  | { mode: 'punchline' | 'draw' | 'debate'; round: RoundContent; entries: Entry[] }
  /** Résultats déjà calculés par le serveur : l'animateur ne fait que commenter. */
  | { mode: 'who' | 'bluff' | 'quiz'; round: RoundContent; facts: string[]; starId: string | null };

export interface JudgeResult {
  playerId: string;
  points: number;
  comment: string;
  saw: string;
  safe: boolean;
}

export interface Verdict {
  results: JudgeResult[];
  /** Réplique de fin de manche. */
  verdict: string;
  winningSide: 'A' | 'B' | null;
  /** Souvenir réutilisable plus tard. */
  highlight: string;
}

export interface Award {
  playerId: string;
  title: string;
  reason: string;
}

export interface HostBrain {
  openShow(ctx: ShowContext): Promise<{ showTitle: string; opening: string }>;
  createRound(ctx: ShowContext, mode: Mode): Promise<RoundContent>;
  /** Relit des textes avant qu'ils soient montrés à tous. */
  screen(ctx: ShowContext, texts: string[], truth: string | null): Promise<{ unsafe: number[]; sameAsTruth: number[] }>;
  judge(ctx: ShowContext, input: JudgeInput): Promise<Verdict>;
  closeShow(ctx: ShowContext): Promise<{ closing: string; awards: Award[] }>;
}
