import { z } from 'zod';
import { UnusableAnswer, type Ask } from './llm.js';

export interface A2AgentOptions {
  apiKey: string;
  /** Racine de l'API au format OpenAI, sans barre finale. */
  baseUrl: string;
  model: string;
  onUsage?: (inputTokens: number, outputTokens: number) => void;
}

/** Réponse d'erreur du service. Le détail reste dans le journal : il peut citer un morceau de la clé. */
export class ServiceError extends Error {
  constructor(readonly status: number, readonly detail: string) {
    super(`erreur API ${status}`);
  }
}

async function call(o: A2AgentOptions, path: string, signal: AbortSignal, body?: object): Promise<any> {
  const response = await fetch(o.baseUrl + path, {
    method: body ? 'POST' : 'GET',
    headers: { authorization: `Bearer ${o.apiKey}`, 'content-type': 'application/json' },
    body: body && JSON.stringify(body),
    signal,
  });
  const text = await response.text();
  if (!response.ok) throw new ServiceError(response.status, text.replace(/\s+/g, ' ').slice(0, 300));
  try {
    return JSON.parse(text);
  } catch {
    throw new UnusableAnswer('Réponse illisible du service');
  }
}

/** Extrait l'objet JSON, même entouré d'un raisonnement ou d'un bloc de code. */
export function extractJson(text: string): unknown {
  const clean = text.replace(/<think>[\s\S]*?<\/think>/g, '');
  const from = clean.indexOf('{');
  const to = clean.lastIndexOf('}');
  if (from < 0 || to < from) throw new UnusableAnswer('Réponse sans JSON');
  try {
    return JSON.parse(clean.slice(from, to + 1));
  } catch {
    throw new UnusableAnswer('JSON invalide');
  }
}

/**
 * Réglages utiles mais pas acceptés par tous les modèles du catalogue, du plus complet au plus simple :
 * réponse immédiate sans réflexion préalable, et JSON garanti.
 */
const EXTRAS = [
  { response_format: { type: 'json_object' }, enable_thinking: false },
  { response_format: { type: 'json_object' } },
  {},
];

/**
 * Questions posées à A2Agent (format OpenAI). Le schéma n'est pas garanti par le service :
 * il est décrit dans la demande, vérifié ici, et une réponse bancale a droit à un second essai.
 */
export function a2agent(o: A2AgentOptions): Ask {
  let level = 0;

  const send = async (messages: object[], signal: AbortSignal) => {
    for (let l = level; ; l++) {
      try {
        const out = await call(o, '/chat/completions', signal, { model: o.model, max_tokens: 4000, messages, ...EXTRAS[l] });
        // Retenu seulement si la version simplifiée passe : une demande refusée pour son contenu ne change rien.
        level = l;
        return out;
      } catch (e) {
        if (!(e instanceof ServiceError && e.status === 400) || l >= EXTRAS.length - 1) throw e;
      }
    }
  };

  return async ({ system, schema, content, timeout }) => {
    const signal = AbortSignal.timeout(timeout);
    const started = Date.now();
    const shape = `Réponds avec un seul objet JSON, sans rien autour, conforme à ce schéma :\n${JSON.stringify(z.toJSONSchema(schema), (k, v) => (k === '$schema' ? undefined : v))}`;
    const parts = [...content, { text: shape }];
    const user = parts.every((p) => 'text' in p)
      ? parts.map((p) => p.text).join('\n\n')
      : parts.map((p) => ('text' in p ? { type: 'text', text: p.text } : { type: 'image_url', image_url: { url: `data:image/png;base64,${p.png}` } }));
    const messages = [{ role: 'system', content: system }, { role: 'user', content: user }];

    for (let attempt = 1; ; attempt++) {
      try {
        const response = await send(messages, signal);
        o.onUsage?.(response.usage?.prompt_tokens ?? 0, response.usage?.completion_tokens ?? 0);
        const choice = response.choices?.[0];
        if (choice?.finish_reason !== 'stop') throw new UnusableAnswer(`Réponse inutilisable (${choice?.finish_reason ?? 'vide'})`);
        const parsed = schema.safeParse(extractJson(String(choice.message?.content ?? '')));
        if (!parsed.success) throw new UnusableAnswer(`Réponse hors format (${parsed.error.issues[0]?.path.join('.')})`);
        return parsed.data as never;
      } catch (e) {
        const worthRetrying = e instanceof UnusableAnswer || (e instanceof ServiceError && (e.status === 429 || e.status >= 500));
        if (e instanceof ServiceError) console.warn(`[ia] A2Agent ${e.status} : ${e.detail}`);
        if (!worthRetrying || attempt >= 2 || Date.now() - started > timeout / 2) throw e;
      }
    }
  };
}

/** Vérifie au démarrage que la clé marche et qu'elle donne accès au modèle choisi. */
export async function checkA2Agent(o: A2AgentOptions): Promise<void> {
  const list = await call(o, '/models', AbortSignal.timeout(15_000));
  const ids: string[] = (list.data ?? []).map((m: { id: string }) => m.id);
  if (!ids.includes(o.model)) throw new Error(`modèle ${o.model} absent, disponibles : ${ids.join(', ') || 'aucun'}`);
}
