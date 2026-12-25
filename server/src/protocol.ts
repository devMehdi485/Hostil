import { z } from 'zod';
import type { Mode } from './catalog.js';
import type { Award, Mood } from './ai/types.js';
import { drawingSchema, type Stroke } from './drawing.js';

export const PROTOCOL = 1;

export const avatarSchema = z.object({
  shape: z.number().int().min(0).max(11),
  color: z.number().int().min(0).max(9),
  face: z.number().int().min(0).max(7),
  extra: z.number().int().min(0).max(9),
});
export type Avatar = z.infer<typeof avatarSchema>;

const name = z.string().min(1).max(40);

export const clientMessage = z.discriminatedUnion('t', [
  z.object({ t: z.literal('hello'), v: z.number().int(), token: z.string().max(200), code: z.string().max(8), name, avatar: avatarSchema }),
  z.object({ t: z.literal('ping') }),
  z.object({ t: z.literal('profile'), name, avatar: avatarSchema }),
  z.object({ t: z.literal('settings'), packId: z.string().max(40), hostId: z.string().max(40), length: z.enum(['short', 'normal']) }),
  z.object({ t: z.literal('start') }),
  z.object({ t: z.literal('submit'), key: z.string().max(20), text: z.string().max(400).optional(), choice: z.string().max(40).optional(), strokes: drawingSchema.optional() }),
  z.object({ t: z.literal('vote'), key: z.string().max(20), choice: z.string().max(40) }),
  z.object({ t: z.literal('skip'), key: z.string().max(20) }),
  z.object({ t: z.literal('react'), emoji: z.number().int().min(0).max(7) }),
  z.object({ t: z.literal('kick'), playerId: z.string().max(40) }),
  z.object({ t: z.literal('replay') }),
  z.object({ t: z.literal('leave') }),
]);
export type ClientMessage = z.infer<typeof clientMessage>;

export type Phase = 'lobby' | 'intro' | 'announce' | 'play' | 'judging' | 'vote' | 'reveal' | 'scores' | 'finale' | 'podium';

export interface PlayerView {
  id: string;
  name: string;
  avatar: Avatar;
  connected: boolean;
  score: number;
  delta: number;
  rank: number;
  prevRank: number;
  done: boolean;
}

export type RevealItem =
  | { kind: 'text'; playerId: string; text: string; points: number; comment: string; side?: 'A' | 'B'; votes?: number }
  | { kind: 'drawing'; playerId: string; strokes: Stroke[]; saw: string; points: number; comment: string }
  | { kind: 'side'; winner: 'A' | 'B'; label: string }
  | { kind: 'who'; tally: { playerId: string; voterIds: string[] }[]; electedIds: string[]; comment: string }
  | { kind: 'bluff'; text: string; authorIds: string[]; voterIds: string[]; truth: boolean; explanation: string }
  | { kind: 'quiz'; question: string; choices: string[]; answerIndex: number; anecdote: string; picks: { playerId: string; choice: number; points: number }[]; index: number };

export interface RoundView {
  index: number;
  total: number;
  mode: Mode;
  title: string;
  final: boolean;
  /** Vrai si le joueur est arrivé pendant la manche : il regarde. */
  spectating: boolean;
  /** Ceux qui jouent cette manche : les retardataires n'y figurent pas. */
  participants: string[];
  prompt: string;
  constraint: string | null;
  sides: { a: string; b: string } | null;
  teams: { a: string[]; b: string[] } | null;
  mySide: 'A' | 'B' | null;
  quiz: { index: number; total: number; choices: string[] } | null;
  submitted: boolean;
  myText: string | null;
  myChoice: string | null;
  options: { id: string; text: string; side?: 'A' | 'B'; mine: boolean }[] | null;
  waitLines: string[];
  reveal: { step: number; steps: number; items: RevealItem[] } | null;
}

export interface Snapshot {
  t: 'state';
  rev: number;
  now: number;
  code: string;
  phase: Phase;
  /** Identifie l'étape en cours : renvoyé avec chaque réponse pour ignorer les retardataires. */
  key: string;
  startedAt: number;
  deadline: number | null;
  paused: { until: number } | null;
  me: string;
  creatorId: string;
  settings: { packId: string; hostId: string; length: 'short' | 'normal' };
  minPlayers: number;
  maxPlayers: number;
  aiLive: boolean;
  players: PlayerView[];
  say: { id: number; text: string; mood: Mood } | null;
  showTitle: string | null;
  round: RoundView | null;
  awards: Award[] | null;
}

export type ServerMessage =
  | { t: 'welcome'; playerId: string; now: number }
  | Snapshot
  | { t: 'react'; from: string; emoji: number }
  | { t: 'pong'; now: number }
  | { t: 'error'; code: ErrorCode; message: string }
  | { t: 'bye'; reason: 'kicked' | 'closed' | 'expired' | 'left' | 'replaced' };

export type ErrorCode = 'version' | 'auth' | 'not_found' | 'full' | 'name' | 'blocked_text' | 'too_true' | 'paywall' | 'players' | 'locked' | 'invalid' | 'rate';
