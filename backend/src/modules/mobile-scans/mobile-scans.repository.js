import { HttpError } from '../../shared/errors/HttpError.js';

/** Gemini adapter: only anonymous pixels and a fixed reading prompt leave the school server. */
export function createMobileScansRepository({ ai = {}, fetchImpl = globalThis.fetch, timeoutMs = 30_000 } = {}) {
  return {
    async read({ imageBase64, mimeType, prompt, questionCount }) {
      if (!ai.geminiApiKey) throw new HttpError(503, 'SCAN_AI_UNAVAILABLE', 'El procesamiento con Gemini no está configurado. Puedes guardar la captura y revisarla manualmente.');
      const model = ai.geminiModel || 'gemini-4-hydrogen';
      if (!/^gemini-[a-z0-9.-]+$/.test(model)) throw new HttpError(503, 'SCAN_AI_UNAVAILABLE', 'Revisa el modelo de Gemini configurado en el servidor.');
      const abort = new AbortController();
      let timer;
      const timeout = new Promise((_, reject) => {
        timer = setTimeout(() => { abort.abort(); reject(new HttpError(504, 'SCAN_AI_TIMEOUT', 'La lectura tardó demasiado. Conserva la captura e inténtalo de nuevo.')); }, timeoutMs);
      });
      try {
        return await Promise.race([timeout, (async () => {
          const response = await fetchImpl(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
            method: 'POST', signal: abort.signal,
            headers: { 'content-type': 'application/json', 'x-goog-api-key': ai.geminiApiKey },
            body: JSON.stringify({ contents: [{ role: 'user', parts: [
              { inlineData: { mimeType, data: imageBase64 } }, { text: prompt },
            ] }], generationConfig: {
              temperature: 0, maxOutputTokens: 6000, responseMimeType: 'application/json',
              thinkingConfig: model.startsWith('gemini-2.5') ? { thinkingBudget: 0 } : { thinkingLevel: 'low' },
              responseJsonSchema: { type: 'object', additionalProperties: false, required: ['answers'], properties: {
                answers: { type: 'array', minItems: questionCount, maxItems: questionCount, items: {
                  type: 'object', additionalProperties: false, required: ['position', 'optionLabel', 'confidence'], properties: {
                    position: { type: 'integer', minimum: 1, maximum: questionCount },
                    optionLabel: { type: ['string', 'null'], enum: ['A', 'B', 'C', 'D', null] },
                    confidence: { type: 'number', minimum: 0, maximum: 1 },
                  },
                } },
              } },
            } }),
          });
          if (response.status === 429) throw new HttpError(503, 'SCAN_AI_RATE_LIMITED', 'Gemini no tiene cuota disponible en este momento. Conserva la captura para reintentar.');
          if (!response.ok) throw new HttpError(502, 'SCAN_AI_ERROR', 'Gemini no pudo leer la hoja. Revisa la configuración del servidor; la captura local sigue disponible.');
          const result = await response.json();
          const candidate = result.candidates?.[0];
          if (candidate?.finishReason !== 'STOP') throw new HttpError(502, 'SCAN_AI_INCOMPLETE', 'La lectura quedó incompleta. Revisa la captura o inténtalo de nuevo.');
          const text = candidate.content?.parts?.filter((part) => typeof part.text === 'string' && !part.thought).map((part) => part.text).join('');
          try { return JSON.parse(text); }
          catch { throw new HttpError(502, 'SCAN_AI_INVALID_RESPONSE', 'No se pudo interpretar la lectura. Puedes capturar las respuestas manualmente.'); }
        })()]);
      } catch (error) {
        if (error instanceof HttpError) throw error;
        throw new HttpError(502, 'SCAN_AI_ERROR', 'No se pudo conectar con Gemini. Conserva la captura e inténtalo cuando haya conexión.');
      } finally { clearTimeout(timer); }
    },
  };
}
