import { createHash, randomBytes, timingSafeEqual } from 'node:crypto';
import { mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { productById, type Entitlement } from './catalog.js';

const sha = (s: string) => createHash('sha256').update(s).digest('hex');

/** Journée de jeu : change à 6 h du matin, heure de Paris, pour ne pas couper une soirée en deux. */
export function gameDay(now = Date.now()): string {
  return new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Paris' }).format(new Date(now - 6 * 3600_000));
}

export class Db {
  private db: DatabaseSync;
  private ipSalt: string;

  constructor(path: string) {
    if (path !== ':memory:') mkdirSync(dirname(path), { recursive: true });
    this.db = new DatabaseSync(path);
    this.db.exec(`
      PRAGMA journal_mode = WAL;
      PRAGMA foreign_keys = ON;
      CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS players (
        id TEXT PRIMARY KEY, secret_hash TEXT NOT NULL,
        created_at INTEGER NOT NULL, last_seen INTEGER NOT NULL,
        pass_until INTEGER NOT NULL DEFAULT 0, free_day TEXT NOT NULL DEFAULT ''
      );
      CREATE TABLE IF NOT EXISTS purchases (
        token_hash TEXT PRIMARY KEY, player_id TEXT REFERENCES players(id) ON DELETE CASCADE,
        product_id TEXT NOT NULL, purchase_token TEXT NOT NULL, order_id TEXT,
        active INTEGER NOT NULL DEFAULT 1, created_at INTEGER NOT NULL
      );
      CREATE INDEX IF NOT EXISTS purchases_player ON purchases(player_id);
      CREATE TABLE IF NOT EXISTS seen_prompts (
        player_id TEXT NOT NULL REFERENCES players(id) ON DELETE CASCADE,
        prompt TEXT NOT NULL, created_at INTEGER NOT NULL, PRIMARY KEY (player_id, prompt)
      );
      CREATE TABLE IF NOT EXISTS free_usage (ip_hash TEXT, day TEXT, count INTEGER NOT NULL, PRIMARY KEY (ip_hash, day));
      CREATE TABLE IF NOT EXISTS ai_usage (day TEXT PRIMARY KEY, calls INTEGER NOT NULL DEFAULT 0, input_tokens INTEGER NOT NULL DEFAULT 0, output_tokens INTEGER NOT NULL DEFAULT 0);
      CREATE TABLE IF NOT EXISTS reports (
        id INTEGER PRIMARY KEY AUTOINCREMENT, player_id TEXT, room TEXT, kind TEXT, content TEXT, reason TEXT, created_at INTEGER NOT NULL
      );
    `);
    const salt = this.db.prepare('SELECT value FROM meta WHERE key = ?').get('ip_salt') as { value: string } | undefined;
    this.ipSalt = salt?.value ?? randomBytes(16).toString('hex');
    if (!salt) this.db.prepare('INSERT INTO meta (key, value) VALUES (?, ?)').run('ip_salt', this.ipSalt);
  }

  close() {
    this.db.close();
  }

  // --- Joueurs -----------------------------------------------------------

  createPlayer(): { playerId: string; token: string } {
    const id = `p_${randomBytes(9).toString('base64url')}`;
    const secret = randomBytes(24).toString('base64url');
    const now = Date.now();
    this.db
      .prepare('INSERT INTO players (id, secret_hash, created_at, last_seen) VALUES (?, ?, ?, ?)')
      .run(id, sha(secret), now, now);
    return { playerId: id, token: `${id}.${secret}` };
  }

  authenticate(token: string | undefined): string | null {
    if (!token || token.length > 200) return null;
    const dot = token.indexOf('.');
    if (dot < 0) return null;
    const id = token.slice(0, dot);
    const row = this.db.prepare('SELECT secret_hash FROM players WHERE id = ?').get(id) as { secret_hash: string } | undefined;
    if (!row) return null;
    const a = Buffer.from(row.secret_hash);
    const b = Buffer.from(sha(token.slice(dot + 1)));
    if (a.length !== b.length || !timingSafeEqual(a, b)) return null;
    this.db.prepare('UPDATE players SET last_seen = ? WHERE id = ?').run(Date.now(), id);
    return id;
  }

  deletePlayer(id: string) {
    this.db.prepare('UPDATE reports SET player_id = NULL WHERE player_id = ?').run(id);
    this.db.prepare('DELETE FROM players WHERE id = ?').run(id);
  }

  // --- Droits ------------------------------------------------------------

  entitlements(playerId: string): Entitlement {
    const out: Entitlement = { packs: [], hosts: [], unlimited: false, passUntil: 0 };
    const row = this.db.prepare('SELECT pass_until FROM players WHERE id = ?').get(playerId) as { pass_until: number } | undefined;
    out.passUntil = row?.pass_until ?? 0;
    const rows = this.db.prepare('SELECT product_id FROM purchases WHERE player_id = ? AND active = 1').all(playerId) as { product_id: string }[];
    for (const { product_id } of rows) {
      const g = productById(product_id)?.grants;
      if (!g) continue;
      out.packs.push(...(g.packs ?? []));
      out.hosts.push(...(g.hosts ?? []));
      if (g.unlimited) out.unlimited = true;
    }
    out.packs = [...new Set(out.packs)];
    out.hosts = [...new Set(out.hosts)];
    return out;
  }

  /**
   * Enregistre un achat vérifié. Un achat définitif suit son propriétaire après une réinstallation :
   * le même jeton est alors réattribué au nouveau joueur. Un consommable ne sert qu'une fois.
   */
  recordPurchase(playerId: string, productId: string, purchaseToken: string, orderId: string | null): 'granted' | 'already' | 'spent' {
    const product = productById(productId);
    if (!product) throw new Error(`Produit inconnu : ${productId}`);
    const key = sha(purchaseToken);
    const known = this.db.prepare('SELECT player_id FROM purchases WHERE token_hash = ?').get(key) as { player_id: string | null } | undefined;
    if (known) {
      if (product.consumable) return known.player_id === playerId ? 'already' : 'spent';
      this.db.prepare('UPDATE purchases SET player_id = ?, active = 1 WHERE token_hash = ?').run(playerId, key);
      return known.player_id === playerId ? 'already' : 'granted';
    }
    this.db
      .prepare('INSERT INTO purchases (token_hash, player_id, product_id, purchase_token, order_id, created_at) VALUES (?, ?, ?, ?, ?, ?)')
      .run(key, playerId, productId, purchaseToken, orderId, Date.now());
    if (product.grants.passHours) {
      const from = Math.max(Date.now(), this.entitlements(playerId).passUntil);
      this.db.prepare('UPDATE players SET pass_until = ? WHERE id = ?').run(from + product.grants.passHours * 3600_000, playerId);
    }
    return 'granted';
  }

  revokePurchase(purchaseToken: string): boolean {
    return this.db.prepare('UPDATE purchases SET active = 0 WHERE token_hash = ? AND active = 1').run(sha(purchaseToken)).changes > 0;
  }

  // --- Partie gratuite ---------------------------------------------------

  hasFreeGame(playerId: string, now = Date.now()): boolean {
    const row = this.db.prepare('SELECT free_day FROM players WHERE id = ?').get(playerId) as { free_day: string } | undefined;
    return !!row && row.free_day !== gameDay(now);
  }

  consumeFreeGame(playerId: string, ip: string, now = Date.now()) {
    const day = gameDay(now);
    this.db.prepare('UPDATE players SET free_day = ? WHERE id = ?').run(day, playerId);
    this.db
      .prepare('INSERT INTO free_usage (ip_hash, day, count) VALUES (?, ?, 1) ON CONFLICT (ip_hash, day) DO UPDATE SET count = count + 1')
      .run(this.hashIp(ip), day);
  }

  freeGamesForIp(ip: string, now = Date.now()): number {
    const row = this.db.prepare('SELECT count FROM free_usage WHERE ip_hash = ? AND day = ?').get(this.hashIp(ip), gameDay(now)) as { count: number } | undefined;
    return row?.count ?? 0;
  }

  private hashIp(ip: string) {
    return sha(this.ipSalt + ip).slice(0, 24);
  }

  // --- Mémoire des manches déjà vues --------------------------------------

  rememberPrompt(playerIds: string[], prompt: string) {
    const st = this.db.prepare('INSERT OR REPLACE INTO seen_prompts (player_id, prompt, created_at) VALUES (?, ?, ?)');
    for (const id of playerIds) {
      try {
        st.run(id, prompt.slice(0, 200), Date.now());
      } catch {
        // Le joueur a supprimé ses données pendant la partie : rien à mémoriser.
      }
    }
  }

  seenPrompts(playerIds: string[], limit = 60): string[] {
    if (!playerIds.length) return [];
    const marks = playerIds.map(() => '?').join(',');
    const rows = this.db
      .prepare(`SELECT prompt, MAX(created_at) AS t FROM seen_prompts WHERE player_id IN (${marks}) GROUP BY prompt ORDER BY t DESC LIMIT ?`)
      .all(...playerIds, limit) as { prompt: string }[];
    return rows.map((r) => r.prompt);
  }

  // --- Suivi de l'IA -------------------------------------------------------

  aiCallsToday(): number {
    const row = this.db.prepare('SELECT calls FROM ai_usage WHERE day = ?').get(gameDay()) as { calls: number } | undefined;
    return row?.calls ?? 0;
  }

  recordAiCall(input: number, output: number) {
    this.db
      .prepare(
        `INSERT INTO ai_usage (day, calls, input_tokens, output_tokens) VALUES (?, 1, ?, ?)
         ON CONFLICT (day) DO UPDATE SET calls = calls + 1, input_tokens = input_tokens + excluded.input_tokens, output_tokens = output_tokens + excluded.output_tokens`,
      )
      .run(gameDay(), input, output);
  }

  // --- Signalements et ménage ----------------------------------------------

  report(playerId: string, room: string, kind: string, content: string, reason: string) {
    this.db
      .prepare('INSERT INTO reports (player_id, room, kind, content, reason, created_at) VALUES (?, ?, ?, ?, ?, ?)')
      .run(playerId, room, kind, content, reason, Date.now());
  }

  /** Efface ce qui n'a plus de raison d'être conservé. */
  cleanup(now = Date.now()) {
    const days = (n: number) => now - n * 86400_000;
    this.db.prepare('DELETE FROM seen_prompts WHERE created_at < ?').run(days(120));
    this.db.prepare('DELETE FROM free_usage WHERE day < ?').run(gameDay(days(2)));
    this.db.prepare('DELETE FROM reports WHERE created_at < ?').run(days(180));
    this.db
      .prepare('DELETE FROM players WHERE last_seen < ? AND id NOT IN (SELECT player_id FROM purchases WHERE player_id IS NOT NULL)')
      .run(days(365));
  }
}
