import assert from 'node:assert/strict';
import { createServer, type Server } from 'node:http';
import type { AddressInfo } from 'node:net';
import { after, before, beforeEach, it } from 'node:test';
import { a2agent, checkA2Agent, extractJson } from '../src/ai/a2agent.js';
import { ResilientBrain } from '../src/ai/brain.js';
import { LocalBrain } from '../src/ai/local.js';
import { LlmBrain } from '../src/ai/llm.js';
import type { ShowContext } from '../src/ai/types.js';
import { sample, startApp, table } from './helpers.js';

/** Faux A2Agent : note les demandes et renvoie ce que le test veut. */
let fake: Server;
let options: { apiKey: string; baseUrl: string; model: string };
let requests: { body: any; auth?: string }[] = [];
let reply: (body: any, n: number) => { status?: number; text?: string; finish?: string };

/** Le schéma voyage dans le texte de la demande. */
const schemaOf = (body: any) => {
  const user = body.messages[1].content;
  const text: string = typeof user === 'string' ? user : user.at(-1).text;
  return JSON.parse(text.slice(text.lastIndexOf('conforme à ce schéma :\n') + 23));
};
const good = (body: any) => ({ text: JSON.stringify(sample(schemaOf(body))) });

before(async () => {
  fake = createServer((req, res) => {
    let raw = '';
    req.on('data', (c) => (raw += c));
    req.on('end', () => {
      const send = (status: number, json: unknown) => {
        res.writeHead(status, { 'content-type': 'application/json' });
        res.end(JSON.stringify(json));
      };
      if (req.headers.authorization !== 'Bearer cle-secrete') return send(401, { error: { message: 'Incorrect key: cle-fausse' } });
      if (req.url === '/v1/models') return send(200, { data: [{ id: 'modele-a' }, { id: 'modele-b' }] });
      if (req.url !== '/v1/chat/completions') return send(404, {});
      const body = JSON.parse(raw);
      requests.push({ body });
      const r = reply(body, requests.length);
      if (r.status) return send(r.status, { error: { message: 'refus' } });
      send(200, { choices: [{ finish_reason: r.finish ?? 'stop', message: { role: 'assistant', content: r.text } }], usage: { prompt_tokens: 100, completion_tokens: 50 } });
    });
  });
  await new Promise<void>((r) => fake.listen(0, '127.0.0.1', r));
  options = { apiKey: 'cle-secrete', baseUrl: `http://127.0.0.1:${(fake.address() as AddressInfo).port}/v1`, model: 'modele-a' };
});
after(() => {
  fake.closeAllConnections();
  fake.close();
});
beforeEach(() => {
  requests = [];
  reply = good;
});

const ctx: ShowContext = {
  hostId: 'victor', packId: 'grand_mix', roundIndex: 1, roundTotal: 8, memory: [], avoid: ['Déjà vu'], seeds: ['une oie'],
  players: [{ id: 'a', name: 'Léa', score: 300 }, { id: 'b', name: 'Tom', score: 900 }],
};
const brain = () => new ResilientBrain(new LlmBrain(a2agent(options)));

it('envoie une demande au format attendu, avec le nom de l’animateur', async () => {
  const b = brain();
  const round = await b.createRound(ctx, 'punchline');
  assert.equal(b.status.lastError, null);
  assert.equal(round.mode === 'punchline' && round.prompt, 'IA prompt');
  const { body } = requests[0]!;
  assert.equal(body.model, 'modele-a');
  assert.deepEqual(body.response_format, { type: 'json_object' });
  assert.equal(body.enable_thinking, false);
  assert.match(body.messages[0].content, /Tu es MEHDI HOSTIL/);
  assert.doesNotMatch(JSON.stringify(body), /victor/i);
  assert.match(body.messages[1].content, /Déjà vu[\s\S]*JSON/);
});

it('envoie les dessins comme images', async () => {
  const b = brain();
  const round = await b.createRound(ctx, 'draw');
  const v = await b.judge(ctx, { mode: 'draw', round, entries: [{ playerId: 'a', strokes: [{ c: 1, w: 1, p: [0, 0, 500, 500] }] }] });
  const image = requests[1]!.body.messages[1].content.find((x: any) => x.type === 'image_url');
  assert.match(image.image_url.url, /^data:image\/png;base64,iVBOR/);
  assert.equal(v.results[0]!.points, 800);
});

it('retente une fois une réponse bancale, puis passe la main à la bibliothèque', async () => {
  const bad = [{ text: 'Bien sûr !' }, { text: '{"title":"coup' }, { text: '{"title":"x"}' }, { text: '{}', finish: 'length' }, { status: 503 }, { status: 429 }];
  for (const first of bad) {
    requests = [];
    reply = (body, n) => (n === 1 ? first : good(body));
    const b = brain();
    const round = await b.createRound(ctx, 'who');
    assert.equal(round.mode === 'who' && round.question, 'IA question ___ ?', JSON.stringify(first));
    assert.equal(b.status.lastError, null);

    requests = [];
    reply = () => first;
    const c = brain();
    const backup = await c.createRound(ctx, 'who');
    assert.ok(backup.mode === 'who' && backup.question.startsWith('Qui de nous'), JSON.stringify(first));
    assert.ok(c.status.lastError);
    assert.equal(requests.length, 2);
  }
});

it('se passe des options que le modèle refuse, et s’en souvient', async () => {
  reply = (body) => ('enable_thinking' in body || 'response_format' in body ? { status: 400 } : good(body));
  const b = brain();
  await b.createRound(ctx, 'who');
  assert.equal(requests.length, 3);
  await b.createRound(ctx, 'who');
  assert.equal(requests.length, 4);
  assert.equal(b.status.lastError, null);
});

it('garde ses options après un refus dû au contenu', async () => {
  reply = () => ({ status: 400 });
  const b = brain();
  await b.createRound(ctx, 'who');
  assert.equal(b.status.lastError, 'erreur API 400');
  reply = good;
  await b.createRound(ctx, 'who');
  assert.equal(requests.at(-1)!.body.enable_thinking, false);
});

it('retrouve le JSON au milieu d’un raisonnement ou d’un bloc de code', () => {
  assert.deepEqual(extractJson('<think>{"non":1}</think>\n```json\n{"a":{"b":2}}\n```'), { a: { b: 2 } });
  assert.throws(() => extractJson('rien'));
});

it('prend les questions de culture dans la bibliothèque, sans les montrer au modèle', async () => {
  const b = new ResilientBrain(new LlmBrain(a2agent(options), new LocalBrain()));
  for (const mode of ['bluff', 'quiz'] as const) {
    const round = await b.createRound(ctx, mode);
    const question = round.mode === 'bluff' ? round.question : round.mode === 'quiz' ? round.questions[0]!.question : '';
    assert.ok(question && !question.startsWith('IA'));
    assert.equal(round.intro, 'IA intro');
    assert.ok(!requests.at(-1)!.body.messages[1].content.includes(question));
  }
  assert.equal((await b.createRound(ctx, 'who')).title, 'IA title');
  assert.equal(b.status.lastError, null);
});

it('vérifie la clé et le modèle au démarrage', async () => {
  await checkA2Agent(options);
  await assert.rejects(checkA2Agent({ ...options, model: 'inconnu' }), /inconnu absent, disponibles : modele-a, modele-b/);
  await assert.rejects(checkA2Agent({ ...options, apiKey: 'cle-fausse' }), /erreur API 401/);
});

it('joue une partie entière', async () => {
  const { app, base } = await startApp(new LlmBrain(a2agent(options), new LocalBrain()));
  try {
    const { bots } = await table(base, ['Léa', 'Tom', 'Zoé'], { packId: 'grand_mix', hostId: 'victor', length: 'short' });
    bots[0]!.send({ t: 'start' });
    const end = await bots[0]!.until((s) => s.phase === 'podium', 30_000);
    assert.equal(end.showTitle, 'IA showTitle');
    assert.ok(end.awards!.every((a) => a.title === 'IA title'));
    assert.equal(app.brain.status.lastError, null);
  } finally {
    await app.stop();
  }
});
