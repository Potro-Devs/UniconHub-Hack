import { HttpError } from '../../shared/errors/HttpError.js';
import { parseScanInput, parseScanReading, scanPrompt } from './mobile-scans.domain.js';

export function createMobileScansService({ repository }) {
  return {
    async read(body) {
      const input = parseScanInput(body);
      const reading = await repository.read({ ...input, prompt: scanPrompt(input.questionCount) });
      try { return parseScanReading(reading, input.questionCount); }
      catch { throw new HttpError(502, 'SCAN_AI_INVALID_RESPONSE', 'La lectura no contiene todas las respuestas válidas. Revisa la captura manualmente.'); }
    },
  };
}
