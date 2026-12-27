import Anthropic from '@anthropic-ai/sdk';
import { config } from '../config.js';
import type { Mode } from '../catalog.js';
import type { Db } from '../db.js';
import { clamp, isBlocked, sameAnswer } from '../moderation.js';
import { a2agent, checkA2Agent, ServiceError } from './a2agent.js';
import { claude, resolveModel } from './claude.js';
import { LlmBrain, type Ask } from './llm.js';
import { LocalBrain } from './local.js';
import type { HostBrain, JudgeInput, RoundContent, ShowContext, Verdict } from './types.js';

const round50 = (n: number, min: number, max: number) => Math.min(max, Math.max(min, Math.round((Number.isFinite(n) ? n : 0) / 50) * 50));

/** Vérifie et met au gabarit une manche écrite par l'IA. Lève une erreur si elle n'est pas jouable. */
export function checkRound(r: RoundContent): RoundContent {
  const need = (ok: boolean, why: string) => {
    if (!ok) throw new Error(`Manche refusée : ${why}`);
  };
  need(!isBlocked(JSON.stringify(r)), 'contenu interdit');
  const base = {
    title: clamp(r.title, 30),
    intro: clamp(r.intro, 160),
    waitLines: r.waitLines.slice(0, 4).map((l) => clamp(l, 90)).filter(Boolean),
  };
  need(base.title.length > 0 && base.intro.length > 0, 'titre vide');
  switch (r.mode) {
    case 'punchline':
      need(r.prompt.trim().length > 5, 'amorce vide');
      return { ...r, ...base, prompt: clamp(r.prompt, 170), constraint: r.constraint?.trim() ? clamp(r.constraint, 48) : null };
    case 'who':
      need(r.question.trim().length > 8, 'question vide');
      return { ...r, ...base, question: clamp(r.question, 150) };
    case 'draw':
      need(r.subject.trim().length > 3, 'sujet vide');
      return { ...r, ...base, subject: clamp(r.subject, 80) };
    case 'debate':
      need(!!r.motion.trim() && !!r.sideA.trim() && !!r.sideB.trim(), 'débat incomplet');
      return { ...r, ...base, motion: clamp(r.motion, 120), sideA: clamp(r.sideA, 26), sideB: clamp(r.sideB, 26) };
    case 'bluff': {
      const truth = clamp(r.truth.replace(/[.\s]+$/, ''), 48);
      const decoys = r.decoys.map((d) => clamp(d, 48)).filter((d) => d && !sameAnswer(d, truth));
      need(r.question.includes('___') && !!truth && decoys.length >= 1, 'bluff incomplet');
      return { ...r, ...base, question: clamp(r.question, 180), truth, decoys: decoys.slice(0, 3), explanation: clamp(r.explanation, 190) };
    }
    case 'quiz': {
      const questions = r.questions
        .filter((q) => q.choices.length === 4 && q.answerIndex >= 0 && q.answerIndex < 4 && new Set(q.choices.map((c) => c.trim().toLowerCase())).size === 4)
        .slice(0, 3)
        .map((q) => ({ question: clamp(q.question, 150), choices: q.choices.map((c) => clamp(c, 36)), answerIndex: q.answerIndex, anecdote: clamp(q.anecdote, 130) }));
      need(questions.length === 3, 'quiz incomplet');
      return { ...r, ...base, questions };
    }
  }
}

/** Remet le verdict au gabarit : un résultat par réponse, points bornés, textes filtrés. */
export async function checkVerdict(v: Verdict, input: JudgeInput, ctx: ShowContext, local: HostBrain): Promise<Verdict> {
  if (!v.verdict.trim() || isBlocked(v.verdict)) throw new Error('Verdict inutilisable');
  const out: Verdict = { ...v, verdict: clamp(v.verdict, 210), highlight: isBlocked(v.highlight) ? '' : clamp(v.highlight, 140), results: [] };
  if ('facts' in input) return out;
  const [min, max] = input.mode === 'debate' ? [50, 500] : [100, 1000];
  let backup: Verdict | null = null;
  for (const e of input.entries) {
    const r = v.results.find((x) => x.playerId === e.playerId);
    if (r && r.comment.trim() && !isBlocked(r.comment)) {
      out.results.push({ ...r, points: r.safe ? round50(r.points, min!, max!) : 0, comment: clamp(r.comment, 170), saw: isBlocked(r.saw) ? '' : clamp(r.saw, 60) });
    } else {
      backup ??= await local.judge(ctx, input);
      const b = backup.results.find((x) => x.playerId === e.playerId)!;
      out.results.push({ ...b, points: r ? round50(r.points, min!, max!) : b.points });
    }
  }
  return out;
}

export interface BrainStatus {
  mode: 'ia' | 'demo';
  model: string | null;
  lastError: string | null;
}

/**
 * Fait passer chaque demande par l'IA, et par la bibliothèque locale au moindre souci :
 * une soirée ne s'arrête jamais à cause du réseau.
 */
export class ResilientBrain implements HostBrain {
  private local = new LocalBrain();
  status: BrainStatus = { mode: 'demo', model: null, lastError: null };

  constructor(private primary: HostBrain | null, private budgetLeft: () => boolean = () => true) {
    if (primary) this.status.mode = 'ia';
  }

  setPrimary(primary: HostBrain, model: string) {
    this.primary = primary;
    this.status = { mode: 'ia', model, lastError: null };
  }

  private async attempt<T>(what: string, ai: (b: HostBrain) => Promise<T>, local: () => Promise<T>): Promise<T> {
    if (!this.primary) return local();
    if (!this.budgetLeft()) {
      this.status.lastError = 'Budget IA du jour atteint';
      return local();
    }
    try {
      const out = await ai(this.primary);
      this.status.lastError = null;
      return out;
    } catch (e) {
      this.status.lastError = describe(e);
      console.warn(`[ia] ${what} : ${this.status.lastError}, la bibliothèque locale prend le relais`);
      return local();
    }
  }

  openShow(ctx: ShowContext) {
    return this.attempt('ouverture', async (b) => {
      const o = await b.openShow(ctx);
      if (!o.opening.trim() || isBlocked(o.opening + ' ' + o.showTitle)) throw new Error('Ouverture inutilisable');
      return { showTitle: clamp(o.showTitle, 40), opening: clamp(o.opening, 330) };
    }, () => this.local.openShow(ctx));
  }

  createRound(ctx: ShowContext, mode: Mode) {
    return this.attempt(`manche ${mode}`, async (b) => checkRound(await b.createRound(ctx, mode)), () => this.local.createRound(ctx, mode));
  }

  /** Version instantanée, si l'IA n'a pas fini d'écrire à temps. */
  createLocalRound(ctx: ShowContext, mode: Mode) {
    return this.local.createRound(ctx, mode);
  }

  screen(ctx: ShowContext, texts: string[], truth: string | null) {
    return this.attempt('contrôle', (b) => b.screen(ctx, texts, truth), () => this.local.screen());
  }

  judge(ctx: ShowContext, input: JudgeInput) {
    return this.attempt('jugement', async (b) => checkVerdict(await b.judge(ctx, input), input, ctx, this.local), () => this.local.judge(ctx, input));
  }

  closeShow(ctx: ShowContext) {
    return this.attempt('clôture', async (b) => {
      const c = await b.closeShow(ctx);
      if (!c.closing.trim() || isBlocked(c.closing)) throw new Error('Clôture inutilisable');
      const backup = await this.local.closeShow(ctx);
      const awards = ctx.players.map((p) => {
        const a = c.awards.find((x) => x.playerId === p.id);
        const ok = a && a.title.trim() && !isBlocked(`${a.title} ${a.reason}`);
        return ok ? { playerId: p.id, title: clamp(a.title, 32), reason: clamp(a.reason, 110) } : backup.awards.find((x) => x.playerId === p.id)!;
      });
      return { closing: clamp(c.closing, 300), awards };
    }, () => this.local.closeShow(ctx));
  }
}

/** Cause d'une panne, en clair. Affichée sur /healthz : jamais le détail renvoyé par le service. */
function describe(e: unknown): string {
  if (e instanceof Anthropic.APIConnectionTimeoutError || (e instanceof Error && e.name === 'TimeoutError')) return 'délai dépassé';
  if (e instanceof Anthropic.APIConnectionError || (e instanceof TypeError && e.message === 'fetch failed')) return 'API injoignable';
  if (e instanceof Anthropic.APIError || e instanceof ServiceError) {
    switch (e.status) {
      case 401: return 'clé API refusée';
      case 402: return 'crédit épuisé';
      case 403: return 'clé API sans accès à ce modèle, ou crédit épuisé';
      case 404: return 'modèle introuvable';
      case 429: return 'limite de débit ou quota atteint';
      default: return `erreur API ${e.status ?? ''}`.trim();
    }
  }
  return (e instanceof Error ? e.message : String(e)).split('\n')[0]!.slice(0, 300);
}

export function buildBrain(db: Db): ResilientBrain {
  const { ai } = config;
  const brain = new ResilientBrain(null, () => db.aiCallsToday() < ai.dailyCallLimit);
  const onUsage = (i: number, o: number) => db.recordAiCall(i, o);

  let prepare: () => Promise<{ ask: Ask; model: string; facts?: HostBrain }>;
  if (ai.a2agent.apiKey) {
    const options = { ...ai.a2agent, onUsage };
    prepare = async () => {
      await checkA2Agent(options);
      // Ces modèles inventent volontiers la « vraie » réponse d'un bluff ou d'un quiz : ces questions viennent de la bibliothèque.
      return { ask: a2agent(options), model: options.model, facts: new LocalBrain() };
    };
  } else if (ai.apiKey) {
    const client = new Anthropic({ apiKey: ai.apiKey });
    prepare = async () => {
      const model = await resolveModel(client, ai.model, ai.family);
      return { ask: claude({ client, model, effort: ai.effort, onUsage }), model };
    };
  } else {
    console.warn('[ia] aucune clé API : mode démo, l’animateur utilise la bibliothèque locale.');
    return brain;
  }

  const connect = (delay: number) => {
    prepare()
      .then(({ ask, model, facts }) => {
        brain.setPrimary(new LlmBrain(ask, facts), model);
        console.log(`[ia] animateur en ligne, modèle ${model}`);
      })
      .catch((e: unknown) => {
        brain.status.lastError = describe(e);
        console.error(`[ia] connexion impossible (${brain.status.lastError}), nouvel essai dans ${delay / 1000} s`);
        setTimeout(() => connect(Math.min(delay * 2, 600_000)), delay).unref();
      });
  };
  connect(15_000);
  return brain;
}
