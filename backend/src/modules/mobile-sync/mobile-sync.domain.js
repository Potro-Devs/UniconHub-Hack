import { createHash } from 'node:crypto';
import { HttpError } from '../../shared/errors/HttpError.js';

export function parseDelivery(method, route, key, body) {
  if (method !== 'POST' || !key) return null;
  const match = route.match(/^\/diagnostics\/assignments\/(\d+)\/(?:answer|complete|questions\/\d+\/hints)$/)
    ?? route.match(/^\/paper\/assignments\/(\d+)\/capture\/\d+$/)
    ?? route.match(/^\/assessments\/groups\/(\d+)\/assignments$/);
  if (!match) return null;
  if (!/^[A-Za-z0-9:._-]{1,128}$/.test(key)) throw new HttpError(400, 'INVALID_MUTATION_KEY', 'El identificador del envío no es válido.');
  const canonical = (value) => Array.isArray(value) ? value.map(canonical) : value && typeof value === 'object'
    ? Object.fromEntries(Object.keys(value).sort().map((name) => [name, canonical(value[name])])) : value;
  return { route, key, requestHash: createHash('sha256').update(JSON.stringify(canonical(body ?? {}))).digest('hex'),
    targetId: Number(match[1]), kind: route.startsWith('/diagnostics') ? 'student' : route.startsWith('/paper') ? 'paper' : 'assignment' };
}
