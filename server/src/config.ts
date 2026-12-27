/** Toute la configuration du serveur vient des variables d'environnement. */
const env = process.env;

const bool = (v: string | undefined, d: boolean) =>
  v === undefined || v === '' ? d : ['1', 'true', 'oui', 'yes'].includes(v.toLowerCase());
const int = (v: string | undefined, d: number) => {
  const n = Number.parseInt(v ?? '', 10);
  return Number.isFinite(n) ? n : d;
};

export const config = {
  port: int(env.PORT, 8080),
  production: env.NODE_ENV === 'production',
  dbPath: env.DB_PATH || './data/hostil.db',
  trustProxy: bool(env.TRUST_PROXY, false),
  publicUrl: env.PUBLIC_URL || '',
  supportEmail: env.SUPPORT_EMAIL || '',
  publisherName: env.PUBLISHER_NAME || 'L’éditeur de Hostil',

  ai: {
    /** Passerelle vers plusieurs modèles, au format OpenAI. Prioritaire si sa clé est présente. */
    a2agent: {
      apiKey: env.A2AGENT_API_KEY || '',
      baseUrl: (env.A2AGENT_BASE_URL || 'https://api.a2agent.me/v1').replace(/\/+$/, ''),
      /** Doit savoir lire une image, pour la manche de dessin. */
      model: env.A2AGENT_MODEL || 'qwen3.8-flash',
    },
    apiKey: env.ANTHROPIC_API_KEY || '',
    /** Laisser vide pour prendre automatiquement le dernier modèle de `family`. */
    model: env.ANTHROPIC_MODEL || '',
    family: (env.ANTHROPIC_MODEL_FAMILY || 'opus').toLowerCase(),
    effort: (env.AI_EFFORT || 'low') as 'low' | 'medium' | 'high',
    /** Garde-fou budgétaire : au-delà, la bibliothèque locale prend le relais jusqu'au lendemain. */
    dailyCallLimit: int(env.AI_DAILY_CALL_LIMIT, 5000),
  },

  billing: {
    /** `google` : vérification réelle. `test` : accepte les jetons « test-… » (jamais en production). */
    mode: (env.BILLING_MODE || 'test') as 'google' | 'test',
    packageName: env.ANDROID_PACKAGE || 'app.hostil.party',
    serviceAccountJson: env.GOOGLE_SERVICE_ACCOUNT_JSON || '',
  },

  limits: {
    minPlayers: Math.max(1, int(env.MIN_PLAYERS, 3)),
    maxPlayers: 8,
    freeGamesPerIpPerDay: int(env.FREE_GAMES_PER_IP, 12),
    /** Multiplie toutes les durées de phase. Sert aux tests automatisés. */
    speed: Number.parseFloat(env.GAME_SPEED || '1') || 1,
  },
};

if (config.production && config.billing.mode === 'test') {
  console.warn('[achats] BILLING_MODE=test est refusé en production : les achats seront rejetés.');
}

export type Config = typeof config;
