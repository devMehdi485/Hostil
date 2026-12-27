import type Anthropic from '@anthropic-ai/sdk';
import { betaZodOutputFormat } from '@anthropic-ai/sdk/helpers/beta/zod';
import { UnusableAnswer, type Ask } from './llm.js';

export interface ClaudeOptions {
  client: Anthropic;
  model: string;
  effort: 'low' | 'medium' | 'high';
  onUsage?: (inputTokens: number, outputTokens: number) => void;
}

/** Questions posées à l'API d'Anthropic, avec un schéma garanti par le fournisseur. */
export function claude(o: ClaudeOptions): Ask {
  return async ({ system, schema, content, timeout }) => {
    const response = await o.client.beta.messages.parse(
      {
        model: o.model,
        max_tokens: 8000,
        // Si le modèle décline une demande anodine, l'API la rejoue sur son modèle de repli.
        betas: ['server-side-fallback-2026-07-01'],
        fallbacks: 'default',
        system: [{ type: 'text', text: system, cache_control: { type: 'ephemeral' } }],
        messages: [{
          role: 'user',
          content: content.map((p) => ('text' in p ? { type: 'text' as const, text: p.text } : { type: 'image' as const, source: { type: 'base64' as const, media_type: 'image/png' as const, data: p.png } })),
        }],
        output_config: { effort: o.effort, format: betaZodOutputFormat(schema) },
      },
      { timeout, maxRetries: 1 },
    );
    const u = response.usage;
    o.onUsage?.(u.input_tokens + (u.cache_creation_input_tokens ?? 0) + (u.cache_read_input_tokens ?? 0), u.output_tokens);
    if (response.stop_reason !== 'end_turn' || response.parsed_output == null) {
      throw new UnusableAnswer(`Réponse inutilisable (${response.stop_reason})`);
    }
    return response.parsed_output as never;
  };
}

/** Modèle demandé, ou à défaut le plus récent de la famille choisie. */
export async function resolveModel(client: Anthropic, wanted: string, family: string): Promise<string> {
  if (wanted) return wanted;
  let best: { id: string; at: number } | null = null;
  for await (const m of client.models.list()) {
    const at = Date.parse(m.created_at) || 0;
    if (m.id.includes(family) && (!best || at > best.at)) best = { id: m.id, at };
  }
  if (!best) throw new Error(`Aucun modèle « ${family} » accessible avec cette clé.`);
  return best.id;
}
