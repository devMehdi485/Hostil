import { createServer, type IncomingMessage, type Server, type ServerResponse } from 'node:http';
import { WebSocketServer, type WebSocket } from 'ws';
import { z } from 'zod';
import { buildBrain, type ResilientBrain } from './ai/brain.js';
import { Billing } from './billing.js';
import { config } from './config.js';
import { Db } from './db.js';
import { Limiter } from './limiter.js';
import { isBlocked } from './moderation.js';
import { landingPage, legalPage } from './pages.js';
import { clientMessage, PROTOCOL, type ErrorCode, type ServerMessage } from './protocol.js';
import type { Conn, Room } from './room.js';
import { Rooms } from './rooms.js';

export interface App {
  server: Server;
  db: Db;
  rooms: Rooms;
  brain: ResilientBrain;
  stop(): Promise<void>;
}

class HttpError extends Error {
  constructor(readonly status: number, readonly code: string, message: string) {
    super(message);
  }
}

const createBody = z.object({ packId: z.string().max(40), hostId: z.string().max(40), length: z.enum(['short', 'normal']) });
const purchaseBody = z.object({ productId: z.string().max(60), token: z.string().min(1).max(4000) });
const reportBody = z.object({ room: z.string().max(8), kind: z.enum(['ia', 'joueur']), content: z.string().max(600), reason: z.string().max(200) });

function ipOf(req: IncomingMessage): string {
  if (config.trustProxy) {
    const fly = req.headers['fly-client-ip'];
    if (typeof fly === 'string') return fly;
    // Chez Render, tout passe par Cloudflare, qui écrase cet en-tête : sans lui, tous les joueurs auraient la même adresse.
    const cloudflare = req.headers['cf-connecting-ip'];
    if (process.env.RENDER && typeof cloudflare === 'string') return cloudflare;
    // Seule la dernière adresse est ajoutée par notre propre proxy ; les précédentes sont falsifiables.
    const fwd = String(req.headers['x-forwarded-for'] ?? '').split(',').at(-1)?.trim();
    if (fwd) return fwd;
  }
  return req.socket.remoteAddress ?? 'inconnu';
}

async function readJson<T extends z.ZodType>(req: IncomingMessage, schema: T): Promise<z.infer<T>> {
  let raw = '';
  for await (const chunk of req) {
    raw += chunk;
    if (raw.length > 20_000) throw new HttpError(413, 'too_big', 'Requête trop lourde.');
  }
  let json: unknown;
  try {
    json = JSON.parse(raw || '{}');
  } catch {
    throw new HttpError(400, 'invalid', 'JSON illisible.');
  }
  const parsed = schema.safeParse(json);
  if (!parsed.success) throw new HttpError(400, 'invalid', 'Requête invalide.');
  return parsed.data;
}

export function createApp(overrides: { db?: Db; brain?: ResilientBrain } = {}): App {
  const db = overrides.db ?? new Db(config.dbPath);
  const brain = overrides.brain ?? buildBrain(db);
  const rooms = new Rooms(db, brain);
  const billing = new Billing(db);
  const signups = new Limiter(20, 6);
  const calls = new Limiter(60, 60);
  const joins = new Limiter(30, 20);

  const me = (id: string) => ({
    playerId: id,
    freeGame: db.hasFreeGame(id),
    entitlements: db.entitlements(id),
  });

  async function route(req: IncomingMessage, res: ServerResponse) {
    const url = new URL(req.url ?? '/', 'http://localhost');
    const path = url.pathname.replace(/\/+$/, '') || '/';
    const ip = ipOf(req);
    const json = (status: number, body: unknown) => {
      res.writeHead(status, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
      res.end(JSON.stringify(body));
    };
    const html = (body: string) => {
      res.writeHead(200, { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'public, max-age=3600', 'content-security-policy': "default-src 'none'; style-src 'unsafe-inline'; img-src data:; base-uri 'none'; form-action 'none'" });
      res.end(body);
    };

    res.setHeader('x-content-type-options', 'nosniff');
    res.setHeader('access-control-allow-origin', '*');
    if (req.method === 'OPTIONS') {
      res.writeHead(204, { 'access-control-allow-headers': 'authorization, content-type', 'access-control-allow-methods': 'GET, POST, DELETE', 'access-control-max-age': '86400' });
      return res.end();
    }

    if (req.method === 'GET') {
      if (path === '/healthz') return json(200, { ok: true, rooms: rooms.size, ia: brain.status.mode, modele: brain.status.model, derniereErreurIA: brain.status.lastError, budgetRestant: Math.max(0, config.ai.dailyCallLimit - db.aiCallsToday()) });
      if (path === '/') return html(landingPage());
      const invite = path.match(/^\/j\/([A-Za-z]{4})$/);
      if (invite) return html(landingPage(invite[1]!.toUpperCase()));
      const page = legalPage(path.slice(1));
      if (page) return html(page);
    }

    if (!path.startsWith('/v1/')) throw new HttpError(404, 'not_found', 'Page introuvable.');
    if (!calls.ok(ip)) throw new HttpError(429, 'rate', 'Doucement ! Réessaie dans un instant.');

    if (req.method === 'POST' && path === '/v1/players') {
      if (!signups.ok(ip)) throw new HttpError(429, 'rate', 'Trop d’inscriptions depuis cette connexion.');
      const created = db.createPlayer();
      return json(201, { ...created, ...me(created.playerId) });
    }

    const id = db.authenticate(req.headers.authorization?.replace(/^Bearer /, ''));
    if (!id) throw new HttpError(401, 'auth', 'Session expirée.');

    if (path === '/v1/me') {
      if (req.method === 'GET') return json(200, me(id));
      if (req.method === 'DELETE') {
        db.deletePlayer(id);
        return json(200, { ok: true });
      }
    }
    if (req.method === 'POST' && path === '/v1/rooms') {
      const body = await readJson(req, createBody);
      const e = db.entitlements(id);
      if (!e.unlimited && e.passUntil < Date.now() && !db.hasFreeGame(id)) throw new HttpError(402, 'paywall', 'Ta partie gratuite du jour est déjà jouée.');
      const room = rooms.create(id, body);
      const why = room.lockedReason(id, body.packId, body.hostId);
      if (why) {
        room.close('closed');
        throw new HttpError(402, 'locked', why);
      }
      return json(201, { code: room.code });
    }
    const lookup = path.match(/^\/v1\/rooms\/([A-Za-z]{4})$/);
    if (req.method === 'GET' && lookup) {
      if (!joins.ok(ip)) throw new HttpError(429, 'rate', 'Trop d’essais. Demande le code à tes amis.');
      const room = rooms.get(lookup[1]!);
      const why = room ? room.canJoin(id) : 'not_found';
      if (why === 'full') throw new HttpError(409, 'full', 'Cette partie est complète : 8 joueurs maximum.');
      if (why) throw new HttpError(404, 'not_found', 'Aucune partie avec ce code.');
      return json(200, { code: room!.code, phase: room!.phase, players: room!.players.size });
    }
    if (req.method === 'POST' && path === '/v1/purchases') {
      const body = await readJson(req, purchaseBody);
      const result = await billing.redeem(id, body.productId, body.token);
      const status = { granted: 200, already: 200, pending: 202, spent: 409, invalid: 400, unavailable: 503 }[result];
      return json(status, { result, ...me(id) });
    }
    if (req.method === 'POST' && path === '/v1/reports') {
      const body = await readJson(req, reportBody);
      db.report(id, body.room, body.kind, body.content, body.reason);
      return json(201, { ok: true });
    }
    throw new HttpError(404, 'not_found', 'Adresse inconnue.');
  }

  const server = createServer((req, res) => {
    route(req, res).catch((e: unknown) => {
      const known = e instanceof HttpError;
      if (!known) console.error('[http]', e);
      if (res.headersSent) return res.destroy();
      res.writeHead(known ? e.status : 500, { 'content-type': 'application/json; charset=utf-8' });
      res.end(JSON.stringify({ code: known ? e.code : 'server', message: known ? e.message : 'La régie a un souci. Réessaie dans un instant.' }));
    });
  });

  const wss = new WebSocketServer({ server, path: '/ws', maxPayload: 160 * 1024, perMessageDeflate: { threshold: 2048 } });
  const alive = new WeakSet<WebSocket>();

  wss.on('connection', (ws, req) => {
    const ip = ipOf(req);
    const speed = new Limiter(40, 600);
    let session: { room: Room; playerId: string } | null = null;
    alive.add(ws);
    ws.on('pong', () => alive.add(ws));
    const conn: Conn = {
      send: (msg: ServerMessage) => {
        if (ws.readyState === ws.OPEN) ws.send(JSON.stringify(msg));
      },
      close: () => ws.close(1000),
    };
    const refuse = (code: ErrorCode, message: string) => {
      conn.send({ t: 'error', code, message });
      ws.close(1008);
    };
    const greeting = setTimeout(() => ws.close(1008), 10_000);

    ws.on('message', (data) => {
      alive.add(ws);
      if (!speed.ok('m')) return refuse('rate', 'Trop de messages.');
      let raw: unknown;
      try {
        raw = JSON.parse(String(data));
      } catch {
        return refuse('invalid', 'Message illisible.');
      }
      const parsed = clientMessage.safeParse(raw);
      if (!parsed.success) return conn.send({ t: 'error', code: 'invalid', message: 'Message refusé.' });
      const msg = parsed.data;
      if (msg.t === 'ping') return conn.send({ t: 'pong', now: Date.now() });

      if (!session) {
        if (msg.t !== 'hello') return refuse('invalid', 'Présente-toi d’abord.');
        clearTimeout(greeting);
        if (msg.v !== PROTOCOL) return refuse('version', 'Mets Hostil à jour pour rejoindre cette partie.');
        if (!joins.ok(ip)) return refuse('rate', 'Trop de connexions. Réessaie dans une minute.');
        const playerId = db.authenticate(msg.token);
        if (!playerId) return refuse('auth', 'Session expirée.');
        const room = rooms.get(msg.code);
        const why = room ? room.canJoin(playerId) : 'not_found';
        if (!room || why) return refuse(why ?? 'not_found', why === 'full' ? 'Cette partie est complète.' : 'Aucune partie avec ce code.');
        if (isBlocked(msg.name)) return refuse('name', 'Ce pseudo ne passe pas l’antenne.');
        session = { room, playerId };
        return room.join(playerId, msg.name, msg.avatar, conn);
      }
      session.room.handle(session.playerId, msg, ip);
    });
    ws.on('close', () => {
      clearTimeout(greeting);
      session?.room.drop(session.playerId, conn);
    });
    ws.on('error', () => ws.terminate());
  });

  // Détecte les téléphones partis sans prévenir (tunnel, batterie, ascenseur).
  const heartbeat = setInterval(() => {
    for (const ws of wss.clients) {
      if (!alive.has(ws)) {
        ws.terminate();
        continue;
      }
      alive.delete(ws);
      ws.ping();
    }
  }, 12_000);
  const chores = setInterval(() => {
    db.cleanup();
    billing.syncRefunds().catch((e: unknown) => console.warn('[achats] remboursements :', e instanceof Error ? e.message : e));
  }, 6 * 3600_000);
  chores.unref();

  return {
    server, db, rooms, brain,
    stop: async () => {
      clearInterval(heartbeat);
      clearInterval(chores);
      rooms.closeAll();
      for (const ws of wss.clients) ws.terminate();
      wss.close();
      const closed = new Promise<void>((r) => server.close(() => r()));
      server.closeAllConnections();
      await closed;
      db.close();
    },
  };
}
