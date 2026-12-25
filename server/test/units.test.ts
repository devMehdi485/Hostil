import assert from 'node:assert/strict';
import { it } from 'node:test';
import { PACKS } from '../src/catalog.js';
import * as lib from '../src/content/library.js';
import { AWARDS, LINES } from '../src/content/lines.js';
import { gameDay } from '../src/db.js';
import { toPngBase64 } from '../src/drawing.js';
import { clamp, isBlocked, sameAnswer } from '../src/moderation.js';
import { planSeconds, planShow } from '../src/plan.js';
import { checkRound } from '../src/ai/brain.js';

it('filtre les insultes haineuses sans bloquer le français courant', () => {
  for (const t of ['sale arabe', 's@le juif', 'espèce de grosse tapette', 'p é d é', 'PÉDÉ!!', 'nique ta mère', 'enculé', 'suicide-toi', 'grosse b1te']) assert.ok(isBlocked(t), t);
  for (const t of ['Une tapette à mouches', 'la pédale du vélo', 'un baiser sur la joue', 'une chatte et ses chatons', 'l’Empire mongol', 'Ça m’habite', 'le Niger et le Nigeria', 'merde alors', 'j’ai un doute', 'la branche', 'sucer un bonbon', 'Bravo !!!', 'la nuit noire', 'violet et violon', 'je m’en fous', 'habite à Montcuq', 'gaz de schiste'])
    assert.ok(!isBlocked(t), t);
});

it('ne bloque aucun texte de la bibliothèque', () => {
  for (const x of [...lib.PUNCHLINES, ...lib.WHOS, ...lib.DRAWS, ...lib.DEBATES, ...lib.BLUFFS, ...lib.QUIZZES, ...Object.values(LINES), ...AWARDS]) assert.ok(!isBlocked(JSON.stringify(x)), JSON.stringify(x));
});

it('propose une bibliothèque valide et sans doublon', () => {
  const base = { intro: 'x', waitLines: [] };
  for (const b of lib.BLUFFS) assert.doesNotThrow(() => checkRound({ mode: 'bluff', ...base, ...b }), b.question);
  for (const q of lib.QUIZZES) assert.equal(new Set(q.c).size, 4, q.q);
  const keys = [...lib.PUNCHLINES.map((x) => x.prompt), ...lib.WHOS.map((x) => x.question), ...lib.DRAWS.map((x) => x.subject), ...lib.QUIZZES.map((x) => x.q)];
  assert.equal(new Set(keys).size, keys.length);
});

it('compare les réponses courtes sans se laisser tromper par la forme', () => {
  assert.ok(sameAnswer('Des Émeus', 'émeus'));
  assert.ok(sameAnswer('un cochon d’Inde', 'cochons d’inde'));
  assert.ok(!sameAnswer('un chat', 'un chien'));
});

it('coupe les textes trop longs à la fin d’un mot', () => {
  assert.equal(clamp('Bonjour tout le monde ici', 16), 'Bonjour tout le…');
  assert.equal(clamp('Court', 16), 'Court');
});

it('compose des soirées de 15 à 20 minutes, variées', () => {
  for (const pack of PACKS)
    for (let n = 3; n <= 8; n++)
      for (let k = 0; k < 60; k++) {
        const plan = planShow(pack.id, n, 'normal');
        const minutes = planSeconds(plan, n) / 60;
        assert.ok(minutes >= 15 && minutes <= 20, `${pack.id} à ${n} : ${minutes.toFixed(1)} min`);
        plan.forEach((m, i) => i && assert.notEqual(m, plan[i - 1], plan.join(' ')));
        assert.ok(new Set(plan).size >= 4, plan.join(' '));
      }
});

it('change de jour à 6 h, heure de Paris', () => {
  assert.equal(gameDay(Date.parse('2026-07-02T01:00:00Z')), '2026-07-01');
  assert.equal(gameDay(Date.parse('2026-07-02T04:30:00Z')), '2026-07-02');
});

it('transforme un dessin en image', async () => {
  const png = Buffer.from(await toPngBase64([{ c: 1, w: 1, p: [100, 100, 900, 900] }, { c: 2, w: 2, p: [500, 500] }]), 'base64');
  assert.equal(png.subarray(1, 4).toString(), 'PNG');
});
