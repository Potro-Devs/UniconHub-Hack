/** Error neutral del proveedor de IA; el servicio lo traduce a HTTP (504 / 429 / 502). */
export class AiClientError extends Error {
  /**
   * @param {'timeout' | 'rate_limited' | 'upstream' | 'aborted'} kind
   * @param {string} message Sin la llave ni datos de la petición.
   * @param {{ retryAfterSeconds?: number }} [extra]
   */
  constructor(kind, message, extra = {}) {
    super(message);
    this.name = 'AiClientError';
    this.kind = kind;
    this.retryAfterSeconds = extra.retryAfterSeconds;
  }
}
