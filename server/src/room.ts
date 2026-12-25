import { hostById, packById, type Mode } from './catalog.js';
import { config } from './config.js';
import type { Db } from './db.js';
import type { ResilientBrain } from './ai/brain.js';
import { drawSeeds } from './ai/seeds.js';
import { fill, linesOf, pick, shuffle } from './ai/local.js';
import { roundKey, type Award, type Entry, type JudgeInput, type JudgeResult, type Mood, type RoundContent, type ShowContext, type Verdict } from './ai/types.js';
import { cleanText, isBlocked, sameAnswer } from './moderation.js';
import { planShow, TIMES } from './plan.js';
import type { Avatar, ClientMessage, ErrorCode, Phase, PlayerView, RevealItem, RoundView, ServerMessage, Snapshot } from './protocol.js';
import type { Stroke } from './drawing.js';

export interface Conn {
  send(msg: ServerMessage): void;
  close(): void;
}

interface Player {
  id: string;
  name: string;
  avatar: Avatar;
  conn: Conn | null;
  lostAt: number;
  score: number;
  delta: number;
  prevRank: number;
  lastReact: number;
}

interface Answer {
  text?: string;
  choice?: string;
  strokes?: Stroke[];
  at: number;
}

interface Option {
  id: string;
  text: string;
  authorIds: string[];
  truth: boolean;
  side?: 'A' | 'B';
}

interface Round {
  content: RoundContent;
  index: number;
  participants: string[];
  answers: Map<string, Answer>;
  votes: Map<string, string>;
  options: Option[];
  teams: { a: string[]; b: string[] } | null;
  quizIndex: number;
  quizItems: Extract<RevealItem, { kind: 'quiz' }>[];
  gains: Map<string, number>;
  items: RevealItem[];
  step: number;
  verdict: string;
  highlight: string;
}

/** Temps laissé à un joueur déconnecté avant de ne plus attendre sa réponse. */
const DROP_PATIENCE = 20_000;
/** Délai avant de confier un salon d'attente abandonné à quelqu'un d'autre. */
const LOBBY_PATIENCE = 180_000;
const PAUSE_LIMIT = 120_000;
const PROMPT_WAIT = 9_000;

const readMs = (...texts: string[]) => 2600 + Math.min(6500, texts.join(' ').length * 48);

export class Room {
  readonly players = new Map<string, Player>();
  phase: Phase = 'lobby';
  creatorId: string;
  /** À qui reviennent les commandes si cette personne se reconnecte. */
  private ownerId: string;
  settings: { packId: string; hostId: string; length: 'short' | 'normal' };
  lastActivity = Date.now();
  closed = false;

  private rev = 0;
  private stepNo = 0;
  private startedAt = Date.now();
  private deadline: number | null = null;
  private timer: NodeJS.Timeout | null = null;
  private onEnd: (() => void) | null = null;
  private paused: { until: number; remaining: number | null; timer: NodeJS.Timeout } | null = null;
  private say: Snapshot['say'] = null;
  private sayId = 0;
  private plan: Mode[] = [];
  private round: Round | null = null;
  private next: Promise<RoundContent> | null = null;
  private memory: string[] = [];
  private playedThisShow: string[] = [];
  private showTitle: string | null = null;
  private awards: Award[] | null = null;
  private payer = { id: '', ip: '' };
  private usesFreeGame = false;
  private banned = new Set<string>();

  constructor(
    readonly code: string,
    creatorId: string,
    settings: Room['settings'],
    private deps: { db: Db; brain: ResilientBrain; onClose: (room: Room) => void },
  ) {
    this.creatorId = this.ownerId = creatorId;
    this.settings = settings;
  }

  // --- Connexions ----------------------------------------------------------

  connectedCount() {
    return [...this.players.values()].filter((p) => p.conn).length;
  }

  canJoin(playerId: string): ErrorCode | null {
    if (this.banned.has(playerId)) return 'not_found';
    if (this.players.has(playerId)) return null;
    return this.players.size >= config.limits.maxPlayers ? 'full' : null;
  }

  join(playerId: string, name: string, avatar: Avatar, conn: Conn) {
    this.lastActivity = Date.now();
    const clean = this.uniqueName(playerId, name);
    let p = this.players.get(playerId);
    const isNew = !p;
    if (p) {
      if (p.conn && p.conn !== conn) {
        p.conn.send({ t: 'bye', reason: 'replaced' });
        p.conn.close();
      }
      p.conn = conn;
      if (this.phase === 'lobby') Object.assign(p, { name: clean, avatar });
    } else {
      const scores = [...this.players.values()].map((x) => x.score);
      p = {
        id: playerId, name: clean, avatar, conn, lostAt: 0, delta: 0, lastReact: 0,
        // Un retardataire démarre à égalité avec le dernier.
        score: this.phase === 'lobby' || !scores.length ? 0 : Math.min(...scores),
        prevRank: this.players.size + 1,
      };
      this.players.set(playerId, p);
    }
    if (playerId === this.ownerId) this.creatorId = playerId;
    else if (!this.players.get(this.creatorId)?.conn && this.phase !== 'lobby') this.migrateCreator();
    if (isNew && this.phase === 'lobby') this.speak(fill(pick(linesOf(this.settings.hostId).lobby), { name: clean }), 'moqueur');
    this.checkPause();
    conn.send({ t: 'welcome', playerId, now: Date.now() });
    this.broadcast();
  }

  drop(playerId: string, conn: Conn) {
    const p = this.players.get(playerId);
    if (this.closed || !p || p.conn !== conn) return;
    p.conn = null;
    p.lostAt = Date.now();
    this.lastActivity = Date.now();
    if (this.phase !== 'lobby') {
      setTimeout(() => {
        if (this.closed || p.conn) return;
        if (this.creatorId === p.id) this.migrateCreator();
        this.maybeFinishEarly();
        this.broadcast();
      }, DROP_PATIENCE * config.limits.speed + 50).unref();
    } else if (this.creatorId === playerId) {
      // Partir inviter des amis sur WhatsApp ne coûte pas sa place ; disparaître, si.
      setTimeout(() => {
        if (this.closed || p.conn || this.creatorId !== p.id) return;
        this.migrateCreator();
        this.broadcast();
      }, LOBBY_PATIENCE * config.limits.speed).unref();
    }
    this.checkPause();
    this.broadcast();
  }

  private remove(playerId: string, reason: 'kicked' | 'left') {
    const p = this.players.get(playerId);
    if (!p) return;
    this.players.delete(playerId);
    p.conn?.send({ t: 'bye', reason });
    p.conn?.close();
    if (!this.players.size) return this.close('closed');
    if (this.creatorId === playerId) this.migrateCreator();
    if (this.ownerId === playerId) this.ownerId = this.creatorId;
    this.checkPause();
    this.maybeFinishEarly();
    this.broadcast();
  }

  private migrateCreator() {
    const heir = [...this.players.values()].find((p) => p.conn);
    if (heir) this.creatorId = heir.id;
  }

  close(reason: 'closed' | 'expired') {
    if (this.closed) return;
    this.closed = true;
    if (this.timer) clearTimeout(this.timer);
    if (this.paused) clearTimeout(this.paused.timer);
    for (const p of this.players.values()) {
      p.conn?.send({ t: 'bye', reason });
      p.conn?.close();
    }
    this.deps.onClose(this);
  }

  /** Suspend la partie s'il ne reste qu'une personne en ligne, et la reprend dès que possible. */
  private checkPause() {
    if (this.closed) return;
    const enough = this.connectedCount() >= Math.min(2, config.limits.minPlayers);
    const inGame = this.phase !== 'lobby' && this.phase !== 'podium';
    if (!enough && inGame && !this.paused) {
      const remaining = this.deadline === null ? null : Math.max(500, this.deadline - Date.now());
      if (this.timer) clearTimeout(this.timer);
      this.paused = { until: Date.now() + PAUSE_LIMIT, remaining, timer: setTimeout(() => this.close('expired'), PAUSE_LIMIT) };
    } else if (this.paused && (enough || !inGame)) {
      const { remaining, timer } = this.paused;
      clearTimeout(timer);
      this.paused = null;
      if (remaining !== null && this.onEnd) this.arm(remaining);
      this.maybeFinishEarly();
    }
  }

  // --- Messages des joueurs --------------------------------------------------

  handle(playerId: string, msg: ClientMessage, ip: string) {
    const p = this.players.get(playerId);
    if (!p) return;
    this.lastActivity = Date.now();
    const isCreator = playerId === this.creatorId;
    const fail = (code: ErrorCode, message: string) => p.conn?.send({ t: 'error', code, message });

    switch (msg.t) {
      case 'profile': {
        if (this.phase !== 'lobby') return;
        if (isBlocked(msg.name)) return fail('name', 'Ce pseudo ne passe pas l’antenne.');
        p.name = this.uniqueName(playerId, msg.name);
        p.avatar = msg.avatar;
        return this.broadcast();
      }
      case 'settings': {
        if (!isCreator || this.phase !== 'lobby') return;
        const why = this.lockedReason(playerId, msg.packId, msg.hostId);
        if (why) return fail('locked', why);
        const changed = msg.hostId !== this.settings.hostId;
        this.settings = { packId: msg.packId, hostId: msg.hostId, length: msg.length };
        if (changed) this.speak(fill(pick(linesOf(msg.hostId).lobby), { name: p.name }), 'moqueur');
        return this.broadcast();
      }
      case 'start':
        if (isCreator && this.phase === 'lobby') this.start(playerId, ip, fail);
        return;
      case 'submit':
        return this.submit(p, msg, fail);
      case 'vote': {
        const r = this.round;
        if (this.phase !== 'vote' || msg.key !== this.key || !r || !r.participants.includes(playerId) || r.votes.has(playerId)) return;
        const option = r.options.find((o) => o.id === msg.choice);
        if (!option) return;
        if (option.authorIds.includes(playerId)) return fail('invalid', 'Voter pour soi ? L’animateur te voit.');
        r.votes.set(playerId, option.id);
        this.maybeFinishEarly();
        return this.broadcast();
      }
      case 'skip':
        if (isCreator && msg.key === this.key && ['intro', 'announce', 'reveal', 'scores', 'finale'].includes(this.phase)) this.finishStep();
        return;
      case 'react': {
        const now = Date.now();
        if (now - p.lastReact < 250) return;
        p.lastReact = now;
        for (const x of this.players.values()) x.conn?.send({ t: 'react', from: playerId, emoji: msg.emoji });
        return;
      }
      case 'kick':
        if (isCreator && msg.playerId !== playerId && this.players.has(msg.playerId)) {
          this.banned.add(msg.playerId);
          this.remove(msg.playerId, 'kicked');
        }
        return;
      case 'replay':
        if (isCreator && this.phase === 'podium') this.backToLobby();
        return;
      case 'leave':
        return this.remove(playerId, 'left');
      default:
        return;
    }
  }

  lockedReason(playerId: string, packId: string, hostId: string): string | null {
    const pack = packById(packId);
    const host = hostById(hostId);
    if (!pack || !host) return 'Ce choix n’existe pas.';
    const e = this.deps.db.entitlements(playerId);
    if (!pack.free && !e.packs.includes(packId)) return `Le pack « ${pack.name} » est à débloquer dans la boutique.`;
    if (!host.free && !e.hosts.includes(hostId)) return `${host.name} est à débloquer dans la boutique.`;
    return null;
  }

  private uniqueName(playerId: string, name: string): string {
    let base = cleanText(name, 14);
    if (!base || isBlocked(base)) base = pick(['Anonyme', 'Mystère', 'Inconnu', 'Figurant']);
    const taken = new Set([...this.players.values()].filter((p) => p.id !== playerId).map((p) => p.name.toLowerCase()));
    let out = base;
    for (let i = 2; taken.has(out.toLowerCase()); i++) out = `${base.slice(0, 12)} ${i}`;
    return out;
  }

  // --- Déroulé ---------------------------------------------------------------

  private get key() {
    return `${this.stepNo}`;
  }

  /** Entre dans une étape. `ms` nul : l'étape dure jusqu'à une action. */
  private enter(phase: Phase, ms: number | null, onEnd: (() => void) | null) {
    if (this.closed) return;
    if (this.timer) clearTimeout(this.timer);
    this.phase = phase;
    this.stepNo++;
    this.startedAt = Date.now();
    this.onEnd = onEnd;
    this.deadline = null;
    if (ms !== null) this.arm(ms * config.limits.speed);
    if (this.paused) {
      if (this.timer) clearTimeout(this.timer);
      this.paused.remaining = ms === null ? null : ms * config.limits.speed;
    }
    this.checkPause();
    this.broadcast();
  }

  private arm(ms: number) {
    this.deadline = Date.now() + ms;
    const grace = this.phase === 'play' || this.phase === 'vote' ? TIMES.grace * 1000 * config.limits.speed : 0;
    this.timer = setTimeout(() => this.finishStep(), ms + grace);
  }

  private finishStep() {
    if (this.closed || this.paused) return;
    const end = this.onEnd;
    if (!end) return;
    this.onEnd = null;
    if (this.timer) clearTimeout(this.timer);
    end();
  }

  private speak(text: string, mood: Mood) {
    this.say = { id: ++this.sayId, text, mood };
  }

  private context(): ShowContext {
    return {
      hostId: this.settings.hostId,
      packId: this.settings.packId,
      players: [...this.players.values()].map((p) => ({ id: p.id, name: p.name, score: p.score })),
      roundIndex: this.round?.index ?? 0,
      roundTotal: this.plan.length,
      memory: this.memory.slice(-6),
      avoid: [...this.playedThisShow].reverse().concat(this.deps.db.seenPrompts([...this.players.keys()])),
      seeds: drawSeeds(),
    };
  }

  private start(playerId: string, ip: string, fail: (c: ErrorCode, m: string) => void) {
    // Seuls les présents jouent : les fantômes du salon libèrent leur place.
    if (this.connectedCount() < config.limits.minPlayers) {
      return fail('players', `Il faut être au moins ${config.limits.minPlayers} pour lancer l’émission.`);
    }
    const why = this.lockedReason(playerId, this.settings.packId, this.settings.hostId);
    if (why) return fail('locked', why);
    const { db } = this.deps;
    const e = db.entitlements(playerId);
    this.usesFreeGame = !e.unlimited && e.passUntil < Date.now();
    if (this.usesFreeGame) {
      if (!db.hasFreeGame(playerId)) return fail('paywall', 'Ta partie gratuite du jour est déjà jouée.');
      if (db.freeGamesForIp(ip) >= config.limits.freeGamesPerIpPerDay) return fail('paywall', 'Trop de parties gratuites depuis cette connexion aujourd’hui.');
    }
    this.payer = { id: playerId, ip };
    for (const p of [...this.players.values()]) if (!p.conn) this.players.delete(p.id);
    for (const p of this.players.values()) Object.assign(p, { score: 0, delta: 0, prevRank: 1 });
    this.plan = planShow(this.settings.packId, this.players.size, this.settings.length);
    this.round = null;
    this.memory = [];
    this.playedThisShow = [];
    this.awards = null;
    this.showTitle = null;

    const ctx = this.context();
    this.next = this.deps.brain.createRound(ctx, this.plan[0]!);
    const started = this.deps.brain.openShow(ctx);
    this.enter('judging', null, null);
    void started.then((show) => {
      if (this.closed || this.phase !== 'judging') return;
      this.showTitle = show.showTitle;
      this.speak(show.opening, 'fier');
      this.enter('intro', Math.max(TIMES.intro * 1000, readMs(show.opening) + 4000), () => void this.announce(0));
    });
  }

  private async announce(index: number) {
    const mode = this.plan[index]!;
    const { brain, db } = this.deps;
    const ctx = { ...this.context(), roundIndex: index };
    const pending = this.next ?? brain.createRound(ctx, mode);
    this.next = null;
    const late = Symbol('late');
    let content = await Promise.race([pending, wait(400).then(() => late)]);
    if (content === late) {
      // L'IA écrit encore : on patiente en plateau, puis on sort une fiche de secours.
      this.speak(pick(linesOf(this.settings.hostId).judging), 'neutre');
      this.enter('judging', null, null);
      content = await Promise.race([pending, wait(PROMPT_WAIT).then(() => brain.createLocalRound(ctx, mode))]);
    }
    if (this.closed) return;
    const c = content as RoundContent;
    const participants = [...this.players.keys()];
    const mixed = shuffle(participants);
    const half = Math.ceil(mixed.length / 2);
    this.round = {
      content: c, index, participants,
      answers: new Map(), votes: new Map(), options: [],
      teams: c.mode === 'debate' ? { a: mixed.slice(0, half), b: mixed.slice(half) } : null,
      quizIndex: 0, quizItems: [], gains: new Map(), items: [], step: 0, verdict: '', highlight: '',
    };
    this.playedThisShow.push(roundKey(c));
    db.rememberPrompt(participants, roundKey(c));
    for (const p of this.players.values()) p.delta = 0;

    // La manche suivante s'écrit pendant que celle-ci se joue.
    if (index + 1 < this.plan.length) {
      this.next = brain.createRound({ ...this.context(), roundIndex: index + 1, seeds: drawSeeds() }, this.plan[index + 1]!);
    }
    this.speak(c.intro, 'moqueur');
    this.enter('announce', Math.max(TIMES.announce * 1000, readMs(c.intro) + 1500), () => this.play());
  }

  private play() {
    const r = this.round!;
    r.answers.clear();
    this.enter('play', TIMES.play[r.content.mode] * 1000, () => void this.afterPlay());
  }

  private submit(p: Player, msg: Extract<ClientMessage, { t: 'submit' }>, fail: (c: ErrorCode, m: string) => void) {
    const r = this.round;
    if (this.phase !== 'play' || msg.key !== this.key || !r || !r.participants.includes(p.id) || r.answers.has(p.id)) return;
    const c = r.content;
    const at = Date.now();
    switch (c.mode) {
      case 'punchline':
      case 'debate':
      case 'bluff': {
        const text = cleanText(msg.text ?? '', c.mode === 'bluff' ? 60 : 140);
        if (!text) return fail('invalid', 'Il manque ta réponse.');
        if (isBlocked(text)) return fail('blocked_text', linesOf(this.settings.hostId).blocked);
        if (c.mode === 'bluff' && sameAnswer(text, c.truth)) return fail('too_true', 'Aïe, c’est la vraie réponse ! Invente autre chose, et garde le secret.');
        r.answers.set(p.id, { text, at });
        break;
      }
      case 'who':
        if (!msg.choice || !r.participants.includes(msg.choice) || !this.players.has(msg.choice)) return;
        r.answers.set(p.id, { choice: msg.choice, at });
        break;
      case 'quiz':
        if (!msg.choice || !/^[0-3]$/.test(msg.choice)) return;
        r.answers.set(p.id, { choice: msg.choice, at });
        break;
      case 'draw':
        if (!msg.strokes?.length) return fail('invalid', 'La toile est vide. C’est un choix, mais non.');
        r.answers.set(p.id, { strokes: msg.strokes, at });
        break;
    }
    this.maybeFinishEarly();
    this.broadcast();
  }

  /** Tout le monde a répondu : inutile d'attendre la fin du chrono. */
  private maybeFinishEarly() {
    const r = this.round;
    if (!r || this.paused || (this.phase !== 'play' && this.phase !== 'vote')) return;
    const book = this.phase === 'play' ? r.answers : r.votes;
    const patience = DROP_PATIENCE * config.limits.speed;
    const waiting = r.participants.some((id) => {
      const p = this.players.get(id);
      if (!p || book.has(id)) return false;
      if (this.phase === 'vote' && !r.options.some((o) => !o.authorIds.includes(id))) return false;
      return p.conn !== null || Date.now() - p.lostAt < patience;
    });
    if (waiting) return;
    if (this.timer) clearTimeout(this.timer);
    this.timer = setTimeout(() => this.finishStep(), 500 * config.limits.speed);
  }

  private async afterPlay() {
    const r = this.round!;
    const c = r.content;
    if (c.mode === 'quiz') return this.quizAnswer();
    const texts = [...r.answers].filter(([, a]) => a.text) as [string, Answer & { text: string }][];

    if (c.mode === 'bluff') {
      const groups: Option[] = [];
      for (const [id, a] of texts) {
        const twin = groups.find((g) => sameAnswer(g.text, a.text));
        if (twin) twin.authorIds.push(id);
        else groups.push({ id: '', text: a.text, authorIds: [id], truth: false });
      }
      this.speak(pick(linesOf(this.settings.hostId).check), 'neutre');
      this.enter('judging', null, null);
      const check = groups.length
        ? await this.deps.brain.screen(this.context(), groups.map((g) => g.text), c.truth)
        : { unsafe: [], sameAsTruth: [] };
      if (this.closed) return;
      // Avoir deviné la vérité sans le savoir mérite les points de la bonne réponse.
      for (const i of check.sameAsTruth) for (const id of groups[i]!.authorIds) this.gain(id, 500);
      const kept = groups.filter((_, i) => !check.unsafe.includes(i) && !check.sameAsTruth.includes(i));
      const options = [...kept, { id: '', text: c.truth, authorIds: [], truth: true }];
      for (const d of c.decoys) {
        if (options.length >= 5) break;
        if (!options.some((o) => sameAnswer(o.text, d))) options.push({ id: '', text: d, authorIds: [], truth: false });
      }
      r.options = shuffle(options).map((o, i) => ({ ...o, id: `o${i}`, text: o.text.charAt(0).toUpperCase() + o.text.slice(1) }));
      return this.enter('vote', TIMES.vote.bluff * 1000, () => void this.afterVote());
    }

    if (c.mode === 'debate' && texts.length >= 2) {
      this.speak(pick(linesOf(this.settings.hostId).check), 'neutre');
      this.enter('judging', null, null);
      const check = await this.deps.brain.screen(this.context(), texts.map(([, a]) => a.text), null);
      if (this.closed) return;
      for (const i of check.unsafe) r.answers.delete(texts[i]![0]);
      r.options = shuffle(texts.filter((_, i) => !check.unsafe.includes(i))).map(([id, a], i) => ({
        id: `o${i}`, text: a.text, authorIds: [id], truth: false, side: r.teams!.a.includes(id) ? 'A' : 'B',
      }));
      if (r.options.length >= 2) return this.enter('vote', TIMES.vote.debate * 1000, () => void this.afterVote());
    }
    await this.afterVote();
  }

  private quizAnswer() {
    const r = this.round!;
    if (r.content.mode !== 'quiz') return;
    const q = r.content.questions[r.quizIndex]!;
    const total = TIMES.play.quiz * 1000 * config.limits.speed;
    const picks = [...r.answers].map(([playerId, a]) => {
      const choice = Number(a.choice);
      const speed = Math.max(0, 1 - (a.at - this.startedAt) / total);
      const points = choice === q.answerIndex ? 200 + Math.round((speed * 130) / 10) * 10 : 0;
      this.gain(playerId, points);
      return { playerId, choice, points };
    });
    r.quizItems.push({ kind: 'quiz', ...q, picks, index: r.quizIndex });
    r.items = r.quizItems;
    r.step = r.quizIndex;
    this.enter('reveal', TIMES.quizAnswer * 1000, () => {
      if (r.quizIndex < 2) {
        r.quizIndex++;
        this.play();
      } else void this.afterVote();
    });
  }

  private gain(playerId: string, points: number) {
    const r = this.round!;
    r.gains.set(playerId, (r.gains.get(playerId) ?? 0) + points);
  }

  private nameOf = (id: string) => this.players.get(id)?.name ?? 'quelqu’un';

  /** Calcule les points, demande le verdict à l'animateur, prépare la révélation. */
  private async afterVote() {
    const r = this.round!;
    const c = r.content;
    this.speak(pick(linesOf(this.settings.hostId).judging), 'neutre');
    this.enter('judging', null, null);
    const pause = wait(2600 * config.limits.speed);
    const ctx = this.context();
    const lines = linesOf(this.settings.hostId);
    let verdict: Verdict;
    let items: RevealItem[] = [];

    if (c.mode === 'punchline' || c.mode === 'draw' || c.mode === 'debate') {
      const sideOf = (id: string) => (r.teams?.a.includes(id) ? 'A' : 'B') as 'A' | 'B';
      const votesFor = (id: string) => {
        const o = r.options.find((x) => x.authorIds.includes(id));
        return o ? [...r.votes.values()].filter((v) => v === o.id).length : 0;
      };
      const entries: Entry[] = r.participants
        .filter((id) => r.answers.has(id) && this.players.has(id))
        .map((id) => ({
          playerId: id, ...r.answers.get(id)!,
          ...(c.mode === 'debate' ? { side: sideOf(id), votes: votesFor(id) } : {}),
        }));
      const input: JudgeInput = { mode: c.mode, round: c, entries };
      verdict = entries.length
        ? await this.deps.brain.judge(ctx, input)
        : { results: [], verdict: 'Personne n’a répondu. J’ai rarement vu un tel niveau de cohésion.', winningSide: null, highlight: '' };
      if (this.closed) return;
      const maxVotes = Math.max(1, ...entries.map((e) => e.votes ?? 0));
      const scored: { r: JudgeResult; e: Entry; points: number }[] = verdict.results.map((res) => {
        const e = entries.find((x) => x.playerId === res.playerId)!;
        const bonus = c.mode === 'debate' && res.safe
          ? Math.round((300 * (e.votes ?? 0)) / maxVotes / 50) * 50 + (verdict.winningSide === e.side ? 200 : 0)
          : 0;
        return { r: res, e, points: res.points + bonus };
      });
      scored.sort((a, b) => a.points - b.points);
      for (const { r: res, e, points } of scored) {
        this.gain(e.playerId, points);
        const comment = res.safe ? res.comment : lines.blocked;
        items.push(
          c.mode === 'draw'
            ? { kind: 'drawing', playerId: e.playerId, strokes: res.safe ? e.strokes! : [], saw: res.saw, points, comment }
            : { kind: 'text', playerId: e.playerId, text: res.safe ? e.text! : 'Réponse coupée par la régie', points, comment, ...(c.mode === 'debate' ? { side: e.side!, votes: e.votes ?? 0 } : {}) },
        );
      }
      if (c.mode === 'debate' && verdict.winningSide) {
        items.unshift({ kind: 'side', winner: verdict.winningSide, label: verdict.winningSide === 'A' ? c.sideA : c.sideB });
      }
    } else if (c.mode === 'who') {
      const tally = new Map<string, string[]>();
      for (const [voter, a] of r.answers) tally.set(a.choice!, [...(tally.get(a.choice!) ?? []), voter]);
      const top = Math.max(0, ...[...tally.values()].map((v) => v.length));
      const elected = [...tally].filter(([, v]) => v.length === top).map(([id]) => id);
      for (const id of elected) {
        for (const voter of tally.get(id)!) this.gain(voter, 700);
        this.gain(id, 300);
      }
      const facts = top
        ? [
            `${elected.map(this.nameOf).join(' et ')} ${elected.length > 1 ? 'arrivent' : 'arrive'} en tête avec ${top} vote${top > 1 ? 's' : ''} sur ${r.answers.size}`,
            ...r.participants.filter((id) => r.answers.get(id)?.choice === id).map((id) => `${this.nameOf(id)} a voté pour soi`),
            ...[...tally].filter(([id]) => !elected.includes(id)).map(([id, v]) => `${this.nameOf(id)} : ${v.length} vote${v.length > 1 ? 's' : ''}`),
          ]
        : ['Personne n’a osé voter'];
      verdict = await this.deps.brain.judge(ctx, { mode: 'who', round: c, facts, starId: elected[0] ?? null });
      if (this.closed) return;
      items = [{
        kind: 'who',
        tally: [...tally].map(([playerId, voterIds]) => ({ playerId, voterIds })).sort((a, b) => b.voterIds.length - a.voterIds.length),
        electedIds: elected,
        comment: verdict.verdict,
      }];
    } else if (c.mode === 'bluff') {
      const voters = (o: Option) => [...r.votes].filter(([, v]) => v === o.id).map(([id]) => id);
      const rivals = Math.max(1, r.participants.length - 1);
      const facts: string[] = [];
      let star: string | null = null;
      let starFooled = 0;
      for (const o of r.options) {
        const fooled = voters(o);
        if (o.truth) {
          for (const id of fooled) this.gain(id, 500);
          facts.push(fooled.length ? `${fooled.map(this.nameOf).join(', ')} : bonne réponse` : 'Personne n’a trouvé la vraie réponse');
        } else if (o.authorIds.length) {
          for (const id of o.authorIds) this.gain(id, Math.round((500 * fooled.length) / rivals / 50) * 50);
          if (fooled.length) facts.push(`${o.authorIds.map(this.nameOf).join(' et ')} a piégé ${fooled.map(this.nameOf).join(', ')} avec « ${o.text} »`);
          if (fooled.length > starFooled) [star, starFooled] = [o.authorIds[0]!, fooled.length];
        } else if (fooled.length) facts.push(`${fooled.map(this.nameOf).join(', ')} est tombé dans le piège de l’animateur : « ${o.text} »`);
      }
      facts.push(`La vraie réponse était « ${c.truth} »`);
      verdict = await this.deps.brain.judge(ctx, { mode: 'bluff', round: c, facts, starId: star });
      if (this.closed) return;
      const shown = r.options.filter((o) => !o.truth && (voters(o).length || o.authorIds.length)).sort((a, b) => voters(a).length - voters(b).length);
      items = [...shown.filter((o) => voters(o).length).slice(-4), r.options.find((o) => o.truth)!].map((o) => ({
        kind: 'bluff', text: o.text, authorIds: o.authorIds, voterIds: voters(o), truth: o.truth, explanation: o.truth ? c.explanation : '',
      }));
    } else {
      const board = r.participants.map((id) => ({ id, pts: r.gains.get(id) ?? 0, good: r.quizItems.filter((q) => q.picks.some((x) => x.playerId === id && x.points > 0)).length }));
      board.sort((a, b) => b.pts - a.pts);
      verdict = await this.deps.brain.judge(ctx, {
        mode: 'quiz', round: c, starId: board[0]?.pts ? board[0].id : null,
        facts: board.map((b) => `${this.nameOf(b.id)} : ${b.good} bonne${b.good > 1 ? 's' : ''} réponse${b.good > 1 ? 's' : ''} sur 3`),
      });
      if (this.closed) return;
    }

    r.verdict = verdict.verdict;
    r.highlight = verdict.highlight;
    await pause;
    if (this.closed) return;
    r.items = items;
    if (items.length) this.reveal(0);
    else this.scores();
  }

  private reveal(step: number) {
    const r = this.round!;
    r.step = step;
    const item = r.items[step]!;
    let ms = 7000;
    if (item.kind === 'text') ms = 1800 + readMs(item.text, item.comment);
    else if (item.kind === 'drawing') ms = 4200 + readMs(item.comment);
    else if (item.kind === 'who') ms = 5500 + readMs(item.comment);
    else if (item.kind === 'bluff') ms = item.truth ? 3500 + readMs(item.explanation) : 5200;
    else if (item.kind === 'side') ms = 4200;
    if ('comment' in item) {
      const mood: Mood = 'points' in item ? (item.points >= 700 ? 'fier' : item.points >= 400 ? 'moqueur' : item.points > 0 ? 'choque' : 'colere') : 'moqueur';
      this.speak(item.comment, mood);
    }
    this.enter('reveal', ms, () => (step + 1 < r.items.length ? this.reveal(step + 1) : this.scores()));
  }

  private ranks(): Map<string, number> {
    const list = [...this.players.values()];
    return new Map(list.map((p) => [p.id, 1 + list.filter((q) => q.score > p.score).length]));
  }

  private scores() {
    const r = this.round!;
    const before = this.ranks();
    const factor = r.index === this.plan.length - 1 ? 2 : 1;
    for (const p of this.players.values()) {
      p.prevRank = before.get(p.id)!;
      p.delta = (r.gains.get(p.id) ?? 0) * factor;
      p.score += p.delta;
    }
    if (r.highlight) this.memory.push(r.highlight);
    if (r.index === 0 && this.usesFreeGame) {
      // La partie gratuite n'est décomptée qu'une fois la première manche jouée.
      this.deps.db.consumeFreeGame(this.payer.id, this.payer.ip);
      this.usesFreeGame = false;
    }
    if (r.content.mode !== 'who') this.speak(r.verdict, 'moqueur');
    const last = r.index + 1 >= this.plan.length;
    const closing = last ? this.deps.brain.closeShow(this.context()) : null;
    this.enter('scores', Math.max(TIMES.scores * 1000, readMs(r.verdict) + 2500), () => {
      if (!closing) return void this.announce(r.index + 1);
      this.speak(pick(linesOf(this.settings.hostId).judging), 'neutre');
      this.enter('judging', null, null);
      void closing.then((end) => {
        if (this.closed) return;
        this.awards = end.awards.filter((a) => this.players.has(a.playerId));
        this.speak(end.closing, 'fier');
        this.enter('finale', Math.max(TIMES.finale * 1000, readMs(end.closing) + 7000), () => this.enter('podium', null, null));
      });
    });
  }

  private backToLobby() {
    for (const p of [...this.players.values()]) if (!p.conn) this.players.delete(p.id);
    for (const p of this.players.values()) Object.assign(p, { score: 0, delta: 0, prevRank: 1 });
    this.round = null;
    this.awards = null;
    this.showTitle = null;
    this.speak(fill(pick(linesOf(this.settings.hostId).lobby), { name: this.nameOf(this.creatorId) }), 'moqueur');
    this.enter('lobby', null, null);
  }

  // --- Vue envoyée à chaque joueur ---------------------------------------------

  broadcast() {
    if (this.closed) return;
    this.rev++;
    for (const p of this.players.values()) p.conn?.send(this.snapshot(p.id));
  }

  snapshot(me: string): Snapshot {
    const ranks = this.ranks();
    const book = this.phase === 'play' ? this.round?.answers : this.phase === 'vote' ? this.round?.votes : undefined;
    const players: PlayerView[] = [...this.players.values()].map((p) => ({
      id: p.id, name: p.name, avatar: p.avatar, connected: !!p.conn,
      score: p.score, delta: p.delta, rank: ranks.get(p.id)!, prevRank: p.prevRank,
      done: book?.has(p.id) ?? false,
    }));
    return {
      t: 'state', rev: this.rev, now: Date.now(), code: this.code,
      phase: this.phase, key: this.key, startedAt: this.startedAt, deadline: this.paused ? null : this.deadline,
      paused: this.paused ? { until: this.paused.until } : null,
      me, creatorId: this.creatorId, settings: this.settings,
      minPlayers: config.limits.minPlayers, maxPlayers: config.limits.maxPlayers,
      aiLive: this.deps.brain.status.mode === 'ia',
      players, say: this.say, showTitle: this.showTitle,
      round: this.round && this.phase !== 'podium' ? this.roundView(me) : null,
      awards: this.awards,
    };
  }

  private roundView(me: string): RoundView {
    const r = this.round!;
    const c = r.content;
    const mine = r.answers.get(me);
    const inPlay = this.phase === 'play' || this.phase === 'judging' || this.phase === 'vote' || this.phase === 'reveal';
    const prompt =
      c.mode === 'quiz' ? c.questions[r.quizIndex]!.question
      : c.mode === 'punchline' ? c.prompt
      : c.mode === 'draw' ? c.subject
      : c.mode === 'debate' ? c.motion
      : c.question;
    return {
      index: r.index, total: this.plan.length, mode: c.mode, title: c.title, final: r.index === this.plan.length - 1,
      spectating: !r.participants.includes(me),
      participants: r.participants.filter((id) => this.players.has(id)),
      prompt: inPlay ? prompt : '',
      constraint: c.mode === 'punchline' ? c.constraint : null,
      sides: c.mode === 'debate' ? { a: c.sideA, b: c.sideB } : null,
      teams: r.teams,
      mySide: r.teams ? (r.teams.a.includes(me) ? 'A' : r.teams.b.includes(me) ? 'B' : null) : null,
      quiz: c.mode === 'quiz' ? { index: r.quizIndex, total: 3, choices: c.questions[r.quizIndex]!.choices } : null,
      submitted: this.phase === 'vote' ? r.votes.has(me) : r.answers.has(me),
      myText: mine?.text ?? null,
      myChoice: this.phase === 'vote' ? (r.votes.get(me) ?? null) : (mine?.choice ?? null),
      options: this.phase === 'vote' ? r.options.map((o) => ({ id: o.id, text: o.text, ...(o.side ? { side: o.side } : {}), mine: o.authorIds.includes(me) })) : null,
      waitLines: c.waitLines,
      reveal: this.phase === 'reveal' ? { step: r.step, steps: c.mode === 'quiz' ? 3 : r.items.length, items: r.items.slice(0, r.step + 1) } : null,
    };
  }
}

const wait = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));
