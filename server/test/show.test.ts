import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import type { Snapshot } from '../src/protocol.js';
import { startApp, table, type App } from './helpers.js';

let app: App;
let base: string;
before(async () => ({ app, base } = await startApp()));
after(() => app.stop());

describe('partie complète', { concurrency: true }, () => {
  for (const n of [3, 5, 8]) {
    it(`va du salon au podium à ${n} joueurs`, async () => {
      const { bots } = await table(base, Array.from({ length: n }, (_, i) => `Joueur${i + 1}`));
      const seen = new Map<number, string>();
      const items = new Set<string>();
      const watch = (s: Snapshot) => {
        if (s.round) seen.set(s.round.index, s.round.mode);
        s.round?.reveal?.items.forEach((i) => items.add(i.kind));
        return s.phase === 'podium';
      };
      bots[0]!.send({ t: 'start' });
      const end = await bots[0]!.until(watch, 60_000);
      const modes = [...seen.values()];
      assert.ok(modes.length >= 5, `au moins 5 manches, ici ${modes.length}`);
      modes.forEach((m, i) => i && assert.notEqual(m, modes[i - 1], 'jamais deux fois le même mode d’affilée'));
      assert.ok(new Set(modes).size >= 3, 'au moins 3 modes différents');
      assert.equal(end.awards?.length, n);
      assert.ok(end.players.some((p) => p.score > 0));
      assert.ok(end.players.every((p) => p.score % 10 === 0 && p.score >= 0));
      assert.equal(Math.min(...end.players.map((p) => p.rank)), 1);
      assert.ok(items.size >= 2);
      bots.forEach((b) => assert.deepEqual(b.errors, []));
    });
  }
});

