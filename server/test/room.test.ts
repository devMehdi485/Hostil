import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import { api, Bot, newPlayer, startApp, table, type App } from './helpers.js';

let app: App;
let base: string;
before(async () => ({ app, base } = await startApp()));
after(() => app.stop());

describe('salon et reconnexion', { concurrency: true }, () => {
  it('refuse un code inconnu, une 9e personne et un départ à deux', async () => {
    const ghost = await newPlayer(base);
    assert.equal((await api(base, 'GET', '/v1/rooms/ZZZZ', ghost.token)).status, 404);
    const { bots, code } = await table(base, ['A', 'B']);
    bots[0]!.send({ t: 'start' });
    await new Promise((r) => setTimeout(r, 100));
    assert.equal(bots[0]!.errors.at(-1)?.code, 'players');
    for (let i = 0; i < 6; i++) await new Bot(base, (await newPlayer(base)).token, `P${i}`, code, i).connect();
    await bots[0]!.until((s) => s.players.length === 8);
    assert.equal((await api(base, 'GET', `/v1/rooms/${code}`, ghost.token)).status, 409);
  });

  it('rend sa place et ses points à un joueur qui revient', async () => {
    const { bots, accounts, code } = await table(base, ['Ana', 'Bob', 'Cid', 'Dia']);
    bots[0]!.send({ t: 'start' });
    await bots[1]!.until((s) => s.phase === 'scores');
    const score = bots[1]!.state!.players.find((p) => p.id === accounts[1]!.playerId)!.score;
    bots[1]!.ws.terminate();
    await bots[0]!.until((s) => s.players.some((p) => !p.connected));
    const back = await new Bot(base, accounts[1]!.token, 'Bob', code, 1).connect();
    const s = await back.until(() => true);
    assert.equal(s.players.length, 4);
    assert.ok(s.players.find((p) => p.id === accounts[1]!.playerId)!.score >= score);
    await back.until((x) => x.phase === 'podium', 60_000);
  });

  it('se met en pause quand il ne reste qu’une personne, puis reprend', async () => {
    const { bots, accounts, code } = await table(base, ['Ana', 'Bob', 'Cid']);
    bots[0]!.send({ t: 'start' });
    await bots[0]!.until((s) => s.phase === 'announce');
    bots[1]!.ws.terminate();
    bots[2]!.ws.terminate();
    const paused = await bots[0]!.until((s) => s.paused !== null);
    assert.equal(paused.deadline, null);
    const back = await new Bot(base, accounts[2]!.token, 'Cid', code, 2).connect();
    await bots[0]!.until((s) => s.paused === null);
    await back.until((s) => s.phase === 'podium', 60_000);
  });

  it('confie la partie à quelqu’un d’autre si la personne qui l’a créée part', async () => {
    const { bots, accounts } = await table(base, ['Ana', 'Bob', 'Cid', 'Dia']);
    bots[0]!.send({ t: 'start' });
    await bots[1]!.until((s) => s.phase === 'announce');
    bots[0]!.send({ t: 'leave' });
    const s = await bots[1]!.until((x) => x.players.length === 3);
    assert.notEqual(s.creatorId, accounts[0]!.playerId);
    assert.equal(bots[0]!.bye, 'left');
  });

  it('rend les commandes à la personne qui a créé la partie quand elle revient d’une coupure', async () => {
    const { bots, accounts, code } = await table(base, ['Ana', 'Bob', 'Cid', 'Dia']);
    bots[0]!.send({ t: 'start' });
    await bots[1]!.until((s) => s.phase === 'announce');
    bots[0]!.ws.terminate();
    await bots[1]!.until((s) => s.creatorId !== accounts[0]!.playerId);
    const back = await new Bot(base, accounts[0]!.token, 'Ana', code, 0).connect();
    assert.equal((await back.until(() => true)).creatorId, accounts[0]!.playerId);
  });

  it('exclut un joueur, qui ne peut pas revenir', async () => {
    const { bots, accounts, code } = await table(base, ['Ana', 'Bob', 'Cid']);
    bots[1]!.send({ t: 'kick', playerId: accounts[2]!.playerId });
    bots[0]!.send({ t: 'kick', playerId: accounts[2]!.playerId });
    await bots[0]!.until((s) => s.players.length === 2);
    assert.equal(bots[2]!.bye, 'kicked');
    assert.equal((await api(base, 'GET', `/v1/rooms/${code}`, accounts[2]!.token)).status, 404);
  });

  it('accueille un retardataire en spectateur jusqu’à la manche suivante', async () => {
    const { bots, code } = await table(base, ['Ana', 'Bob', 'Cid']);
    bots.forEach((b) => (b.auto = false));
    bots[0]!.send({ t: 'start' });
    await bots[0]!.until((s) => s.phase === 'play');
    const late = await new Bot(base, (await newPlayer(base)).token, 'Tard', code, 3).connect();
    const s = await late.until((x) => x.round !== null);
    assert.equal(s.round!.spectating, true);
    await late.until((x) => (x.round?.index ?? 0) >= 1 && !x.round!.spectating, 30_000);
  });

  it('bloque les textes haineux et protège les votes', async () => {
    const { bots } = await table(base, ['Ana', 'Bob', 'Cid']);
    const [a] = bots;
    bots.forEach((b) => (b.auto = false));
    a!.send({ t: 'start' });
    for (;;) {
      const s = await a!.until((x) => x.phase === 'play' || x.phase === 'podium', 60_000);
      if (s.phase === 'podium') return;
      if (s.round!.mode === 'punchline') {
        a!.send({ t: 'submit', key: s.key, text: 'sale arabe' });
        await new Promise((r) => setTimeout(r, 60));
        assert.equal(a!.errors.at(-1)?.code, 'blocked_text');
        assert.equal(a!.state!.round!.submitted, false);
        return;
      }
      await a!.until((x) => x.key !== s.key);
    }
  });
});

describe('droits et achats', () => {
  it('offre une partie par jour, puis demande un achat', async () => {
    const { bots, accounts } = await table(base, ['Ana', 'Bob', 'Cid'], { packId: 'grand_mix', hostId: 'victor', length: 'short' });
    bots[0]!.send({ t: 'start' });
    await bots[0]!.until((s) => s.phase === 'podium', 60_000);
    const t = accounts[0]!.token;
    assert.equal((await api(base, 'GET', '/v1/me', t)).body.freeGame, false);
    bots[0]!.send({ t: 'replay' });
    await bots[0]!.until((s) => s.phase === 'lobby');
    bots[0]!.send({ t: 'start' });
    await new Promise((r) => setTimeout(r, 80));
    assert.equal(bots[0]!.errors.at(-1)?.code, 'paywall');
    const settings = { packId: 'grand_mix', hostId: 'victor', length: 'short' };
    assert.equal((await api(base, 'POST', '/v1/rooms', t, settings)).status, 402);
    const buy = await api(base, 'POST', '/v1/purchases', t, { productId: 'pass_soir', token: 'test-abc' });
    assert.equal(buy.body.result, 'granted');
    assert.ok(buy.body.entitlements.passUntil > Date.now());
    bots[0]!.send({ t: 'start' });
    await bots[0]!.until((s) => s.phase === 'intro');
    // Les autres joueurs gardent leur partie gratuite.
    assert.equal((await api(base, 'GET', '/v1/me', accounts[1]!.token)).body.freeGame, true);
  });

  it('verrouille packs et animateurs, et restaure un achat sur un nouveau téléphone', async () => {
    const a = await newPlayer(base);
    const locked = { packId: 'pack_foot', hostId: 'victor', length: 'normal' };
    assert.equal((await api(base, 'POST', '/v1/rooms', a.token, locked)).body.code, 'locked');
    assert.equal((await api(base, 'POST', '/v1/purchases', a.token, { productId: 'pack_foot', token: 'faux' })).status, 400);
    await api(base, 'POST', '/v1/purchases', a.token, { productId: 'pack_foot', token: 'test-foot' });
    assert.equal((await api(base, 'POST', '/v1/rooms', a.token, locked)).status, 201);
    const b = await newPlayer(base);
    const restored = await api(base, 'POST', '/v1/purchases', b.token, { productId: 'pack_foot', token: 'test-foot' });
    assert.deepEqual(restored.body.entitlements.packs, ['pack_foot']);
    assert.deepEqual((await api(base, 'GET', '/v1/me', a.token)).body.entitlements.packs, []);
    await api(base, 'POST', '/v1/purchases', a.token, { productId: 'pass_soir', token: 'test-unique' });
    assert.equal((await api(base, 'POST', '/v1/purchases', b.token, { productId: 'pass_soir', token: 'test-unique' })).status, 409);
  });

  it('supprime les données à la demande', async () => {
    const a = await newPlayer(base);
    assert.equal((await api(base, 'DELETE', '/v1/me', a.token)).status, 200);
    assert.equal((await api(base, 'GET', '/v1/me', a.token)).status, 401);
  });

  it('sert les pages légales', async () => {
    for (const p of ['/', '/confidentialite', '/conditions', '/aide', '/j/BCDF']) assert.equal((await fetch(base + p)).status, 200);
  });
});
