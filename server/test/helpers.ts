import type { AddressInfo } from 'node:net';
import WebSocket from 'ws';
import { ResilientBrain } from '../src/ai/brain.js';
import type { HostBrain } from '../src/ai/types.js';
import { config } from '../src/config.js';
import { Db } from '../src/db.js';
import { PROTOCOL, type ServerMessage, type Snapshot } from '../src/protocol.js';
import { createApp, type App } from '../src/server.js';

export async function startApp(primary: HostBrain | null = null, speed = 0.008) {
  // Chaque requête de test arrive d'une adresse différente : les limites par IP ne se déclenchent pas.
  config.trustProxy = true;
  config.limits.speed = speed;
  config.limits.minPlayers = 3;
  const app = createApp({ db: new Db(':memory:'), brain: new ResilientBrain(primary) });
  await new Promise<void>((r) => app.server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${(app.server.address() as AddressInfo).port}`;
  return { app, base };
}

const randomIp = () => Array.from({ length: 4 }, () => Math.floor(Math.random() * 256)).join('.');

export async function api(base: string, method: string, path: string, token?: string, body?: unknown) {
  const res = await fetch(base + path, {
    method,
    headers: { 'content-type': 'application/json', 'x-forwarded-for': randomIp(), ...(token ? { authorization: `Bearer ${token}` } : {}) },
    ...(body ? { body: JSON.stringify(body) } : {}),
  });
  return { status: res.status, body: (await res.json()) as any };
}

export const newPlayer = async (base: string) => (await api(base, 'POST', '/v1/players')).body as { playerId: string; token: string };

/** Joueur automatique : répond à chaque étape comme le ferait un téléphone. */
export class Bot {
  ws!: WebSocket;
  state: Snapshot | null = null;
  errors: { code: string; message: string }[] = [];
  bye: string | null = null;
  phases: string[] = [];
  auto = true;
  answer: (s: Snapshot) => string = (s) => `Réponse de ${this.name} pour ${s.round?.title ?? ''}`;
  private lastKey = '';
  private watchers: { ok: (s: Snapshot) => boolean; done: (s: Snapshot) => void }[] = [];

  constructor(readonly base: string, readonly token: string, readonly name: string, readonly code: string, readonly index = 0) {}

  async connect() {
    this.ws = new WebSocket(`${this.base.replace('http', 'ws')}/ws`, { headers: { 'x-forwarded-for': randomIp() } });
    this.ws.on('message', (d) => this.receive(JSON.parse(String(d)) as ServerMessage));
    this.ws.on('error', () => {});
    await new Promise<void>((r, j) => {
      this.ws.once('open', () => r());
      this.ws.once('error', j);
    });
    this.send({ t: 'hello', v: PROTOCOL, token: this.token, code: this.code, name: this.name, avatar: { shape: this.index % 12, color: this.index % 10, face: 0, extra: 0 } });
    return this;
  }

  send(m: unknown) {
    this.ws.send(JSON.stringify(m));
  }

  until(ok: (s: Snapshot) => boolean, ms = 8_000): Promise<Snapshot> {
    if (this.state && ok(this.state)) return Promise.resolve(this.state);
    return new Promise((done, fail) => {
      const timer = setTimeout(() => fail(new Error(`${this.name} attend toujours (phase ${this.state?.phase}, erreurs ${JSON.stringify(this.errors)})`)), ms);
      this.watchers.push({ ok, done: (s) => (clearTimeout(timer), done(s)) });
    });
  }

  private receive(m: ServerMessage) {
    if (m.t === 'error') this.errors.push(m);
    if (m.t === 'bye') this.bye = m.reason;
    if (m.t !== 'state') return;
    this.state = m;
    if (this.phases.at(-1) !== m.phase) this.phases.push(m.phase);
    this.watchers = this.watchers.filter((w) => !(w.ok(m) && (w.done(m), true)));
    if (this.auto && m.key !== this.lastKey) {
      this.lastKey = m.key;
      this.play(m);
    }
  }

  play(s: Snapshot) {
    const r = s.round;
    if (!r || r.spectating || r.submitted) return;
    if (s.phase === 'play') {
      if (r.mode === 'quiz') this.send({ t: 'submit', key: s.key, choice: String(this.index % 4) });
      else if (r.mode === 'who') this.send({ t: 'submit', key: s.key, choice: s.players[(this.index + r.index) % s.players.length]!.id });
      else if (r.mode === 'draw') this.send({ t: 'submit', key: s.key, strokes: [{ c: this.index % 8, w: 1, p: [100, 100, 500, 500, 900, 200] }, { c: 1, w: 2, p: [300, 300] }] });
      else this.send({ t: 'submit', key: s.key, text: this.answer(s).slice(0, 60) });
    } else if (s.phase === 'vote') {
      const o = r.options!.filter((x) => !x.mine);
      this.send({ t: 'vote', key: s.key, choice: o[this.index % o.length]!.id });
    }
  }
}

export async function table(base: string, names: string[], settings = { packId: 'grand_mix', hostId: 'victor', length: 'normal' }) {
  const accounts = await Promise.all(names.map(() => newPlayer(base)));
  const created = await api(base, 'POST', '/v1/rooms', accounts[0]!.token, settings);
  const code = created.body.code as string;
  const bots: Bot[] = [];
  for (const [i, name] of names.entries()) bots.push(await new Bot(base, accounts[i]!.token, name, code, i).connect());
  await bots[0]!.until((s) => s.players.length === names.length);
  return { bots, accounts, code };
}

export type { App };

/** Fabrique une réponse valide à partir du schéma reçu. */
export function sample(schema: any, key = ''): any {
  if (schema.$ref) return null;
  if (schema.anyOf) return sample(schema.anyOf[0], key);
  if (schema.enum) return schema.enum[0];
  switch (schema.type) {
    case 'object': return Object.fromEntries(Object.entries(schema.properties).map(([k, v]) => [k, sample(v, k)]));
    case 'array': {
      const n = key === 'questions' ? 3 : key === 'choices' ? 4 : key === 'unsafe' || key === 'sameAsTruth' ? 0 : key === 'results' || key === 'awards' ? 8 : 2;
      return Array.from({ length: n }, (_, i) => {
        const x = sample(schema.items, key);
        if (typeof x === 'string') return `${x} ${i + 1}`;
        if (x && typeof x === 'object' && 'player' in x) x.player = i + 1;
        return x;
      });
    }
    case 'integer': return key === 'points' ? 780 : 1;
    case 'boolean': return true;
    default: return key === 'question' ? 'IA question ___ ?' : `IA ${key}`;
  }
}
