import type { Mode } from '../catalog.js';
import { BLUFFS, DEBATES, DRAWS, PUNCHLINES, QUIZZES, WHOS } from '../content/library.js';
import { AWARDS, LINES, WINNER_AWARD, type HostLines } from '../content/lines.js';
import { roundKey, type Award, type HostBrain, type JudgeInput, type RoundContent, type ShowContext, type Verdict } from './types.js';

export const pick = <T>(list: readonly T[]): T => list[Math.floor(Math.random() * list.length)]!;
export const shuffle = <T>(list: readonly T[]): T[] => {
  const a = [...list];
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [a[i], a[j]] = [a[j]!, a[i]!];
  }
  return a;
};

export const linesOf = (hostId: string): HostLines => LINES[hostId] ?? LINES.victor!;
export const fill = (line: string, vars: Record<string, string>) => line.replace(/\{(\w+)\}/g, (_, k: string) => vars[k] ?? '');
export const joinNames = (names: string[]) =>
  names.length < 2 ? (names[0] ?? '') : `${names.slice(0, -1).join(', ')} et ${names.at(-1)}`;

/** Parmi les éléments du pack et les généraux, préfère le pack et ce qui n'a pas été vu. */
function draw<T extends { pack?: string }>(items: T[], packId: string, key: (t: T) => string, avoid: string[], n = 1): T[] {
  const seen = avoid.join(' | ');
  const allowed = items.filter((i) => !i.pack || i.pack === packId);
  const rank = (i: T) => (seen.includes(key(i)) ? 10 : 0) + (i.pack ? 0 : packId === 'grand_mix' ? 0 : 1.2) + Math.random() * 2;
  return allowed.map((i) => [rank(i), i] as const).sort((a, b) => a[0] - b[0]).slice(0, n).map(([, i]) => i);
}

/** Animateur sans IA : contenus écrits à la main, notes approximatives et assumées comme telles. */
export class LocalBrain implements HostBrain {
  async openShow(ctx: ShowContext) {
    const names = joinNames(ctx.players.map((p) => p.name));
    const star = pick(ctx.players);
    return {
      showTitle: pick([`Le procès de ${star.name}`, 'La soirée de trop', `Tout le monde contre ${star.name}`, 'Le grand malaise', 'Personne ne sortira digne']),
      opening: fill(pick(linesOf(ctx.hostId).opening), { names }),
    };
  }

  async createRound(ctx: ShowContext, mode: Mode): Promise<RoundContent> {
    const lines = linesOf(ctx.hostId);
    const base = { intro: pick(lines.announce[mode]), waitLines: shuffle(lines.wait) };
    switch (mode) {
      case 'punchline': {
        const [i] = draw(PUNCHLINES, ctx.packId, (x) => x.prompt, ctx.avoid);
        return { mode, ...base, title: i!.title, prompt: i!.prompt, constraint: i!.constraint ?? null };
      }
      case 'who': {
        const [i] = draw(WHOS, ctx.packId, (x) => x.question, ctx.avoid);
        return { mode, ...base, title: i!.title, question: i!.question };
      }
      case 'draw': {
        const [i] = draw(DRAWS, ctx.packId, (x) => x.subject, ctx.avoid);
        return { mode, ...base, title: i!.title, subject: i!.subject };
      }
      case 'debate': {
        const [i] = draw(DEBATES, ctx.packId, (x) => x.motion, ctx.avoid);
        return { mode, ...base, title: i!.title, motion: i!.motion, sideA: i!.sideA, sideB: i!.sideB };
      }
      case 'bluff': {
        const [i] = draw(BLUFFS, ctx.packId, (x) => x.question, ctx.avoid);
        return { mode, ...base, title: i!.title, question: i!.question, truth: i!.truth, decoys: i!.decoys, explanation: i!.explanation };
      }
      case 'quiz': {
        const items = draw(QUIZZES, ctx.packId, (x) => x.q, ctx.avoid, 3);
        return {
          mode,
          ...base,
          title: pick(['Quiz éclair', 'Interro surprise', 'Culture en vrac']),
          questions: items.map((i) => {
            const choices = shuffle(i.c);
            return { question: i.q, choices, answerIndex: choices.indexOf(i.c[0]), anecdote: i.note };
          }),
        };
      }
    }
  }

  async screen() {
    return { unsafe: [], sameAsTruth: [] };
  }

  async judge(ctx: ShowContext, input: JudgeInput): Promise<Verdict> {
    const lines = linesOf(ctx.hostId);
    const nameOf = (id: string | null) => ctx.players.find((p) => p.id === id)?.name ?? 'personne';
    if ('facts' in input) {
      const bank = input.mode === 'who' ? lines.who : input.mode === 'bluff' ? lines.bluff : lines.quiz;
      const verdict = fill(pick(bank), { name: nameOf(input.starId) });
      return { results: [], verdict, winningSide: null, highlight: input.facts[0] ?? '' };
    }
    const max = input.mode === 'debate' ? 500 : 1000;
    const used = new Set<string>();
    const fresh = (bank: string[]) => {
      const line = pick(bank.filter((l) => !used.has(l)).length ? bank.filter((l) => !used.has(l)) : bank);
      used.add(line);
      return line;
    };
    const results = input.entries.map((e) => {
      const effort = e.strokes
        ? Math.min(1, e.strokes.reduce((n, s) => n + s.p.length, 0) / 500) * 0.6 + Math.min(1, new Set(e.strokes.map((s) => s.c)).size / 4) * 0.4
        : Math.min(1, (e.text ?? '').split(/\s+/).length / 9);
      const share = 0.25 + effort * 0.35 + Math.random() * 0.4;
      const points = Math.round((share * max) / 50) * 50;
      const bank = share > 0.75 ? lines.high : share > 0.5 ? lines.mid : lines.low;
      return {
        playerId: e.playerId,
        points,
        comment: fill(fresh(bank), { name: nameOf(e.playerId) }),
        saw: e.strokes ? pick(['Une patate avec des ambitions', 'Un nuage en colère', 'Mon divorce', 'Un poulet, ou la Belgique', 'Une tentative']) : '',
        safe: true,
      };
    });
    const best = [...results].sort((a, b) => b.points - a.points)[0];
    let winningSide: 'A' | 'B' | null = null;
    let verdict = fill(pick(lines.verdict), { name: nameOf(best?.playerId ?? null) });
    if (input.mode === 'debate' && input.round.mode === 'debate') {
      const total = (s: 'A' | 'B') => {
        const list = input.entries.filter((e) => e.side === s);
        const pts = list.reduce((n, e) => n + (e.votes ?? 0) * 200 + (results.find((r) => r.playerId === e.playerId)?.points ?? 0), 0);
        return list.length ? pts / list.length : 0;
      };
      winningSide = total('A') >= total('B') ? 'A' : 'B';
      verdict = fill(pick(lines.debate), { side: winningSide === 'A' ? input.round.sideA : input.round.sideB });
    }
    const star = input.entries.find((e) => e.playerId === best?.playerId);
    return { results, verdict, winningSide, highlight: star?.text ? `${nameOf(star.playerId)} a répondu « ${star.text} » à « ${roundKey(input.round)} »` : '' };
  }

  async closeShow(ctx: ShowContext) {
    const ranked = [...ctx.players].sort((a, b) => b.score - a.score);
    const titles = shuffle(AWARDS);
    const awards: Award[] = ranked.map((p, i) => ({ playerId: p.id, ...(i === 0 ? WINNER_AWARD : titles[(i - 1) % titles.length]!) }));
    return { closing: fill(pick(linesOf(ctx.hostId).closing), { name: ranked[0]?.name ?? 'Personne' }), awards };
  }
}
