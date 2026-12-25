import { GoogleAuth } from 'google-auth-library';
import { productById } from './catalog.js';
import { config } from './config.js';
import type { Db } from './db.js';

export type PurchaseResult = 'granted' | 'already' | 'spent' | 'pending' | 'invalid' | 'unavailable';

const API = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications';

/** Vérifie chaque achat auprès de Google : le téléphone n'est jamais cru sur parole. */
export class Billing {
  private auth: GoogleAuth | null = null;

  constructor(private db: Db) {
    const raw = config.billing.serviceAccountJson;
    if (config.billing.mode === 'google' && raw) {
      const credentials = JSON.parse(raw.trim().startsWith('{') ? raw : Buffer.from(raw, 'base64').toString('utf8')) as { client_email: string; private_key: string };
      this.auth = new GoogleAuth({ credentials, scopes: ['https://www.googleapis.com/auth/androidpublisher'] });
    }
  }

  async redeem(playerId: string, productId: string, token: string): Promise<PurchaseResult> {
    const product = productById(productId);
    if (!product || !token) return 'invalid';
    if (config.billing.mode === 'test') {
      if (config.production) return 'unavailable';
      return token.startsWith('test-') ? this.db.recordPurchase(playerId, productId, token, null) : 'invalid';
    }
    if (!this.auth) return 'unavailable';
    const url = `${API}/${config.billing.packageName}/purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(token)}`;
    const client = await this.auth.getClient();
    try {
      const { data } = await client.request<{ purchaseState?: number; orderId?: string }>({ url, timeout: 10_000 });
      if (data.purchaseState === 2) return 'pending';
      if (data.purchaseState !== 0) return 'invalid';
      const result = this.db.recordPurchase(playerId, productId, token, data.orderId ?? null);
      // Sans accusé de réception sous trois jours, Google rembourse l'achat.
      if (result !== 'spent') {
        await client.request({ url: `${url}:${product.consumable ? 'consume' : 'acknowledge'}`, method: 'POST', timeout: 10_000 }).catch((e: unknown) => {
          console.warn('[achats] accusé de réception à refaire :', e instanceof Error ? e.message : e);
        });
      }
      return result;
    } catch (e) {
      const status = (e as { status?: number; response?: { status?: number } }).response?.status ?? (e as { status?: number }).status;
      if (status === 400 || status === 404 || status === 410) return 'invalid';
      console.error('[achats] vérification impossible :', e instanceof Error ? e.message : e);
      return 'unavailable';
    }
  }

  /** Retire les droits des achats remboursés ou annulés sur les 30 derniers jours. */
  async syncRefunds(): Promise<number> {
    if (!this.auth) return 0;
    const client = await this.auth.getClient();
    let revoked = 0;
    let page: string | undefined;
    do {
      const url = `${API}/${config.billing.packageName}/purchases/voidedpurchases${page ? `?token=${encodeURIComponent(page)}` : ''}`;
      const { data } = await client.request<{ voidedPurchases?: { purchaseToken: string }[]; tokenPagination?: { nextPageToken?: string } }>({ url, timeout: 15_000 });
      for (const v of data.voidedPurchases ?? []) if (this.db.revokePurchase(v.purchaseToken)) revoked++;
      page = data.tokenPagination?.nextPageToken;
    } while (page);
    return revoked;
  }
}
