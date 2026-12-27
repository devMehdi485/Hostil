/**
 * Remplit un salon de joueurs factices, pour tester seul.
 *
 *   npm run bots -- RFKT            trois robots rejoignent le salon RFKT
 *   npm run bots -- RFKT 5          cinq robots
 *   npm run bots -- --show 4        quatre robots créent un salon et jouent une émission entière
 *
 * Options : --url http://…  --short  --pack pack_foot  --host josette  --record fichier.json
 */
import { writeFileSync } from 'node:fs';
import WebSocket from 'ws';
import type { Snapshot } from '../src/protocol.js';
import type { Stroke } from '../src/drawing.js';

const args = process.argv.slice(2);
const option = (name: string) => {
  const i = args.indexOf(`--${name}`);
  return i < 0 ? undefined : args.splice(i, 2)[1];
};
const flag = (name: string) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 && !!args.splice(i, 1);
};
const base = option('url') ?? process.env.HOSTIL_URL ?? 'http://localhost:8080';
const record = option('record');
const packId = option('pack') ?? 'grand_mix';
const hostId = option('host') ?? 'victor';
const length = flag('short') ? 'short' : 'normal';
const show = flag('show');
const code = show ? undefined : args.shift()?.toUpperCase();
const count = Number(args.shift() ?? (show ? 4 : 3));
if (!show && !code) {
  console.error('Usage : npm run bots -- CODE [nombre]   ou   npm run bots -- --show [nombre]');
  process.exit(1);
}

const NAMES = ['Léa', 'Karim', 'Zoé', 'Bastien', 'Inès', 'Tonton Marc', 'Ousmane', 'Jo'];
const LINES = [
  'Un barbecue avec mon ex et son nouveau barbecue', 'C’est pas moi, c’est le chat', 'Une raclette en plein mois d’août',
  'Le wifi du voisin', 'J’ai demandé à ma mère, elle est d’accord avec moi', 'Trois chaises en plastique et beaucoup d’espoir',
  'Parce que sinon à quoi bon avoir des genoux', 'Un pigeon diplômé', 'Mon banquier en pleure encore', 'Le karaoké de 4 h du matin',
];
const BLUFFS = ['Un fromage breton', 'La reine Victoria', 'Un impôt sur les barbes', '412 kilomètres', 'Un trampoline royal', 'Le ministère du goûter'];

const pick = <T>(list: readonly T[]): T => list[Math.floor(Math.random() * list.length)]!;
const pause = (min: number, max: number) => new Promise((r) => setTimeout(r, min + Math.random() * (max - min)));
const speed = Number(process.env.GAME_SPEED ?? 1);

function doodle(): Stroke[] {
  const ring = (cx: number, cy: number, r: number, c: number, w: number): Stroke => ({
    c, w, p: Array.from({ length: 34 }, (_, i) => [Math.round(cx + r * Math.cos(i / 5.2)), Math.round(cy + r * 0.92 * Math.sin(i / 5.2))]).flat(),
  });
  const color = 1 + Math.floor(Math.random() * 6);
  return [
    ring(500, 470, 270, color, 2), ring(410, 400, 26, 0, 1), ring(600, 400, 26, 0, 1),
    { c: 0, w: 1, p: [380, 560, 430, 620, 500, 640, 570, 620, 630, 550] },
    { c: color, w: 1, p: [500, 740, 495, 900, 380, 980] }, { c: color, w: 1, p: [496, 900, 620, 975] },
    { c: 1 + ((color + 2) % 6), w: 2, p: [330, 210, 420, 90, 500, 200, 590, 80, 680, 215] },
  ];
}

interface Bot { token: string; id: string; name: string }

async function register(i: number): Promise<Bot> {
  const r = await fetch(`${base}/v1/players`, { method: 'POST' });
  if (!r.ok) throw new Error(`Inscription refusée (${r.status}). Le serveur tourne-t-il sur ${base} ?`);
  const j = (await r.json()) as { playerId: string; token: string };
  return { id: j.playerId, token: j.token, name: NAMES[i % NAMES.length]! };
}

const recorded = new Map<string, Snapshot>();

/** Joue jusqu'à la fermeture du salon, et revient après une coupure, comme l'app. */
async function play(bot: Bot, room: string, i: number): Promise<void> {
  for (let drops = 0; drops < 8; drops++) {
    if ((await connect(bot, room, i)) === 'over') return;
    await pause(400, 1500);
    console.log(`${bot.name} revient après une coupure`);
  }
}

function connect(bot: Bot, room: string, i: number): Promise<'over' | 'dropped'> {
  return new Promise((done) => {
    const ws = new WebSocket(`${base.replace(/^http/, 'ws')}/ws`);
    const send = (m: object) => ws.readyState === ws.OPEN && ws.send(JSON.stringify(m));
    let acted = '';
    ws.on('open', () => send({ t: 'hello', v: 1, token: bot.token, code: room, name: bot.name, avatar: { shape: (i * 5 + 1) % 12, color: (i * 3) % 10, face: (i * 2 + 1) % 8, extra: (i * 4 + 1) % 10 } }));
    // 1000 et 1008 : le serveur a fini ou refuse. Tout le reste est une coupure.
    ws.on('close', (code) => done(code === 1000 || code === 1008 ? 'over' : 'dropped'));
    ws.on('error', () => done('dropped'));
    ws.on('message', async (raw) => {
      const s = JSON.parse(String(raw)) as Snapshot | { t: string; message?: string };
      if (s.t === 'error') console.log(`${bot.name} : ${(s as { message: string }).message}`);
      if (s.t !== 'state') return;
      const st = s as Snapshot;
      if (record && i === 0) keep(st);
      const r = st.round;
      if (show && i === 0) {
        if (st.phase === 'lobby' && st.players.length === count && acted !== 'start') {
          acted = 'start';
          setTimeout(() => send({ t: 'start' }), 300);
        }
        if (st.phase === 'podium') {
          console.log(`\n${st.showTitle}\n${[...st.players].sort((a, b) => a.rank - b.rank).map((p) => `${p.rank}. ${p.name} ${p.score}`).join('\n')}`);
          setTimeout(() => finish(), 400);
        }
      }
      if (!r || r.spectating || r.submitted || acted === st.phase + st.key) return;
      if (st.phase !== 'play' && st.phase !== 'vote') return;
      acted = st.phase + st.key;
      await pause(1800 * speed, 9000 * speed);
      if (st.phase === 'vote') {
        const others = r.options!.filter((o) => !o.mine);
        if (others.length) send({ t: 'vote', key: st.key, choice: pick(others).id });
        return;
      }
      const m = { t: 'submit', key: st.key };
      if (r.mode === 'quiz') send({ ...m, choice: String(Math.floor(Math.random() * 4)) });
      else if (r.mode === 'who') send({ ...m, choice: pick(r.participants) });
      else if (r.mode === 'draw') send({ ...m, strokes: doodle() });
      else send({ ...m, text: r.mode === 'bluff' ? pick(BLUFFS) : pick(LINES) });
    });
  });
}

/** Garde un exemple de chaque écran : la matière des tests visuels de l'app. */
function keep(s: Snapshot) {
  const r = s.round;
  const kind = r?.reveal ? `-${r.reveal.items.at(-1)!.kind}` : '';
  const key = `${s.phase}${r && s.phase !== 'scores' && s.phase !== 'finale' ? `-${r.mode}` : ''}${kind}${(s.phase === 'play' || s.phase === 'vote') && r?.submitted ? '-fait' : ''}`;
  recorded.set(key, s);
}

function finish() {
  if (record) {
    writeFileSync(record, JSON.stringify(Object.fromEntries([...recorded].sort(([a], [b]) => a.localeCompare(b))), null, 1));
    console.log(`${recorded.size} écrans enregistrés dans ${record}`);
  }
  process.exit(0);
}

const bots = await Promise.all(Array.from({ length: count }, (_, i) => register(i)));
let room = code;
if (!room) {
  const r = await fetch(`${base}/v1/rooms`, { method: 'POST', headers: { authorization: `Bearer ${bots[0]!.token}`, 'content-type': 'application/json' }, body: JSON.stringify({ packId, hostId, length }) });
  const j = (await r.json()) as { code?: string; message?: string };
  if (!j.code) throw new Error(j.message ?? 'Création refusée');
  room = j.code;
}
console.log(`${count} robots dans le salon ${room}`);
await Promise.all(bots.map(async (b, i) => {
  await new Promise((r) => setTimeout(r, i * 350));
  return play(b, room!, i);
}));
