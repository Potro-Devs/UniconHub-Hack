/**
 * Cliente de Claude (inyectable). Sin `ANTHROPIC_API_KEY` devuelve `null` y el SDK ni se carga:
 * la función de IA queda deshabilitada y el resto de la app sigue igual.
 *
 * La llave solo vive en este cierre: nunca se registra en logs ni se devuelve al frontend.
 */
import { AiClientError } from './AiClientError.js';

/**
 * @param {{ apiKey?: string | null, model: string, timeoutMs: number }} options
 * @returns {null | { generateStructured: (req: { system: string, user: string, schema: object, maxTokens: number, signal?: AbortSignal }) => Promise<{ output: unknown, usage: { inputTokens: number, outputTokens: number }, stopReason: string }> }}
 */
export function createClaudeClient({ apiKey, model, timeoutMs }) {
  if (!apiKey) return null;

  let sdkPromise = null;
  const loadSdk = () => {
    sdkPromise ??= import('@anthropic-ai/sdk').then(({ default: Anthropic }) => ({
      Anthropic,
      client: new Anthropic({ apiKey }),
    }));
    return sdkPromise;
  };

  return {
    async generateStructured({ system, user, schema, maxTokens, signal }) {
      const { Anthropic, client } = await loadSdk();
      let response;
      try {
        // Sin `temperature`/`top_p`/`thinking: disabled`: en Opus 5.5 regresan 400.
        // `fallbacks: 'default'`: si el modelo declina por política, la API reintenta en su modelo de respaldo.
        response = await client.beta.messages.create(
          {
            model,
            max_tokens: maxTokens,
            betas: ['server-side-fallback-2026-07-01'],
            fallbacks: 'default',
            output_config: { effort: 'medium', format: { type: 'json_schema', schema } },
            system,
            messages: [{ role: 'user', content: user }],
          },
          { signal, timeout: timeoutMs, maxRetries: 1 },
        );
      } catch (error) {
        if (error instanceof Anthropic.APIUserAbortError) throw new AiClientError('aborted', 'Generación cancelada.');
        if (error instanceof Anthropic.APIConnectionTimeoutError) throw new AiClientError('timeout', 'Se agotó el tiempo de espera.');
        if (error instanceof Anthropic.RateLimitError) {
          const retryAfter = Number(error.headers?.get?.('retry-after'));
          throw new AiClientError('rate_limited', 'El servicio de IA está saturado.', {
            retryAfterSeconds: Number.isFinite(retryAfter) ? retryAfter : 60,
          });
        }
        if (error instanceof Anthropic.APIError) {
          throw new AiClientError('upstream', `El servicio de IA respondió ${error.status ?? 'sin estado'}.`);
        }
        throw error;
      }

      const usage = {
        inputTokens: response.usage?.input_tokens ?? 0,
        outputTokens: response.usage?.output_tokens ?? 0,
      };
      // `stop_reason` antes que el contenido: `refusal` o `max_tokens` no traen JSON utilizable.
      if (response.stop_reason !== 'end_turn') return { output: null, usage, stopReason: response.stop_reason };

      const text = response.content.find((block) => block.type === 'text')?.text ?? '';
      try {
        return { output: JSON.parse(text), usage, stopReason: response.stop_reason };
      } catch {
        throw new AiClientError('upstream', 'La respuesta de la IA no es JSON válido.');
      }
    },
  };
}
