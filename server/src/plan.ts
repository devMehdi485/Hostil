import { packById, type Mode } from './catalog.js';

/** Durées de base, en secondes. */
export const TIMES = {
  intro: 13,
  announce: 7.5,
  play: { quiz: 16, punchline: 60, who: 25, draw: 70, debate: 70, bluff: 55 } satisfies Record<Mode, number>,
  vote: { bluff: 30, debate: 30 },
  quizAnswer: 6.5,
  scores: 8,
  finale: 16,
  /** Tolérance après la fin du chrono, pour les réponses encore en route. */
  grace: 1.2,
};

/** Estimation réaliste : les groupes répondent en moyenne aux deux tiers du temps imparti. */
export function estimate(mode: Mode, players: number): number {
  const shell = TIMES.announce + TIMES.scores + 6;
  const play = TIMES.play[mode] * 0.72;
  switch (mode) {
    case 'quiz': return shell + 3 * (12 + TIMES.quizAnswer);
    case 'who': return shell + play + 11;
    case 'punchline': return shell + play + players * 7.5;
    case 'draw': return shell + play + 4 + players * 8;
    case 'debate': return shell + play + 3 + 21 + players * 7 + 5;
    case 'bluff': return shell + play + 3 + 21 + Math.min(players, 5) * 5.5 + 7;
  }
}

const OPENERS: Mode[] = ['quiz', 'who', 'punchline'];
const FINALES: Mode[] = ['punchline', 'draw', 'debate'];

export const planSeconds = (plan: Mode[], players: number) =>
  TIMES.intro + TIMES.finale + plan.reduce((n, m) => n + estimate(m, players), 0);

/** Durée visée, en minutes. */
const TARGETS = { short: [7.5, 10.5], normal: [15.5, 18.5] } as const;

/**
 * Compose une soirée : une manche facile pour commencer, une manche créative pour finir,
 * jamais deux fois le même mode d'affilée, et une durée totale dans la cible.
 */
export function planShow(packId: string, players: number, length: 'short' | 'normal'): Mode[] {
  const weights = packById(packId)!.weights;
  const all = Object.keys(weights) as Mode[];
  const [min, max] = TARGETS[length].map((m) => m * 60) as [number, number];
  const middle = (min + max) / 2;

  const draw = (allowed: Mode[], used: Map<Mode, number>): Mode => {
    const scored = allowed.map((m) => ({ m, w: weights[m] / (1 + 1.6 * (used.get(m) ?? 0)) }));
    let r = Math.random() * scored.reduce((n, x) => n + x.w, 0);
    for (const { m, w } of scored) if ((r -= w) <= 0) return m;
    return scored[0]!.m;
  };
  const attempt = (): Mode[] => {
    const used = new Map<Mode, number>();
    const plan: Mode[] = [];
    const add = (pool: Mode[]) => {
      const m = draw(pool.filter((x) => x !== plan.at(-1)), used);
      used.set(m, (used.get(m) ?? 0) + 1);
      plan.push(m);
    };
    add(OPENERS);
    while (planSeconds(plan, players) + estimate('punchline', players) < min) add(all);
    add(FINALES);
    return plan;
  };

  let best = attempt();
  const gap = (p: Mode[]) => Math.abs(planSeconds(p, players) - middle) + (new Set(p).size < (length === 'normal' ? 4 : 3) ? 1e6 : 0);
  for (let i = 0; i < 60 && gap(best) > (max - min) / 2; i++) {
    const other = attempt();
    if (gap(other) < gap(best)) best = other;
  }
  return best;
}
