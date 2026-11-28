/**
 * Cliente de Gemini (inyectable), con la misma interfaz que `claude.client.js`.
 * Sin `GEMINI_API_KEY` devuelve `null` y el SDK ni se carga: la función de IA queda deshabilitada.
 *
 * La llave solo vive en este cierre: nunca se registra en logs ni se devuelve al frontend.
 */
import { AiClientError } from './AiClientError.js';

/** `finishReason` de Gemini → el `stopReason` que espera el servicio (`end_turn` = respuesta completa). */
const STOP_REASONS = Object.freeze({ STOP: 'end_turn', MAX_TOKENS: 'max_tokens' });

/**
 * @param {{ apiKey?: string | null, model: string }} options
 * @returns {null | { generateStructured: (req: { system: string, user: string, schema: object, maxTokens: number, signal?: AbortSignal }) => Promise<{ output: unknown, usage: { inputTokens: number, outputTokens: number }, stopReason: string }> }}
 */
export function createGeminiClient({ apiKey, model }) {
  if (!apiKey) return null;

  let sdkPromise = null;
  const loadSdk = () => {
    sdkPromise ??= import('@google/genai').then(({ GoogleGenAI, ApiError }) => ({
      ApiError,
      client: new GoogleGenAI({ apiKey }),
    }));
    return sdkPromise;
  };

  return {
    async generateStructured({ system, user, schema, maxTokens, signal }) {
      const { ApiError, client } = await loadSdk();
      let response;
      try {
        // El tiempo de espera lo pone el servicio en `signal` (AbortSignal.timeout).
        response = await client.models.generateContent({
          model,
          contents: user,
          config: {
            systemInstruction: system,
            responseMimeType: 'application/json',
            responseJsonSchema: schema,
            maxOutputTokens: maxTokens,
            abortSignal: signal,
          },
        });
      } catch (error) {
        if (signal?.aborted) throw new AiClientError('aborted', 'Generación cancelada.');
        if (error instanceof ApiError) {
          if (error.status === 429) {
            throw new AiClientError('rate_limited', 'El servicio de IA está saturado.', { retryAfterSeconds: 60 });
          }
          throw new AiClientError('upstream', `El servicio de IA respondió ${error.status ?? 'sin estado'}.`);
        }
        throw new AiClientError('upstream', 'No se pudo conectar con el servicio de IA.');
      }

      const meta = response.usageMetadata ?? {};
      const usage = {
        inputTokens: meta.promptTokenCount ?? 0,
        outputTokens: (meta.candidatesTokenCount ?? 0) + (meta.thoughtsTokenCount ?? 0),
      };
      // Respuesta bloqueada (sin candidatos) o cortada por seguridad → `refusal`: no trae JSON utilizable.
      const finishReason = response.candidates?.[0]?.finishReason;
      const stopReason = STOP_REASONS[finishReason] ?? 'refusal';
      if (stopReason !== 'end_turn') return { output: null, usage, stopReason };

      try {
        return { output: JSON.parse(response.text ?? ''), usage, stopReason };
      } catch {
        throw new AiClientError('upstream', 'La respuesta de la IA no es JSON válido.');
      }
    },
  };
}

