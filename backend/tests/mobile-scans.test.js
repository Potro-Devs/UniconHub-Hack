import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createApp } from '../src/app.js';
import { openDatabase } from '../src/config/database.js';
import { runMigrations } from '../src/db/migrate.js';
import { MAX_SCAN_IMAGE_BYTES, parseScanInput, parseScanReading } from '../src/modules/mobile-scans/mobile-scans.domain.js';
import { configWith, silentLogger, startServer, tokenFor } from './helpers.js';

const png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC';
const input = { imageBase64: png, mimeType: 'image/png', questionCount: 2, anonymousCropConfirmed: true };
const teacher = tokenFor({ sub: '1', role: 'teacher', schoolId: 1 });
const student = tokenFor({ sub: '1', role: 'student', schoolId: 1, groupId: 1 });
const result = { answers: [{ position: 1, optionLabel: 'A', confidence: .95 }, { position: 2, optionLabel: null, confidence: 0 }] };
const providerResult = (value = result, overrides = {}) => new Response(JSON.stringify({ candidates: [{ finishReason: 'STOP', content: { parts: [{ text: JSON.stringify(value) }] }, ...overrides }] }), { status: 200 });

async function withServer(options, action) {
  const db = openDatabase(':memory:');
  runMigrations(db);
  const config = configWith({ GEMINI_API_KEY: 'test-provider-key', ...options.config });
  const server = await startServer(createApp({ db, config, logger: silentLogger, scanFetch: options.fetchImpl ?? (async () => providerResult()), scanTimeoutMs: options.timeoutMs }));
  try { await action(server); } finally { await server.close(); db.close(); }
}

test('la lectura móvil exige sesión docente', async () => {
  await withServer({}, async (server) => {
    assert.equal((await server.call('POST', '/api/v1/mobile/scans/read', { body: input })).status, 401);
    assert.equal((await server.call('POST', '/api/v1/mobile/scans/read', { body: input, token: student })).status, 403);
  });
});

test('sólo envía a Gemini el recorte y ordinales, devuelve lectura provisional sin guardar', async () => {
  let called = false;
  await withServer({ fetchImpl: async (url, options) => {
    called = true;
    assert.equal(url, 'https://generativelanguage.googleapis.com/v1beta/models/gemini-4-hydrogen:generateContent');
    assert.equal(options.headers['x-goog-api-key'], 'test-provider-key');
    const request = JSON.parse(options.body);
    assert.equal(request.contents.length, 1);
    assert.deepEqual(request.contents[0].parts[0].inlineData, { mimeType: 'image/png', data: png });
    assert.equal(request.contents[0].parts.length, 2);
    assert.ok(!options.body.includes('studentId'));
    assert.ok(!options.body.includes('schoolId'));
    return providerResult({ ...result, warnings: ['texto no confiable que no debe propagarse'] });
  } }, async (server) => {
    const response = await server.call('POST', '/api/v1/mobile/scans/read', { token: teacher, body: input });
    assert.equal(response.status, 200);
    assert.deepEqual(response.body.data.answers, result.answers);
    assert.equal(response.body.data.requiresTeacherConfirmation, true);
    assert.equal(response.body.data.warnings.length, 1);
    assert.ok(!JSON.stringify(response.body).includes('texto no confiable'));
    assert.equal(called, true);
  });
});

test('rechaza nombres/campos extra, falta de confirmación, formato falso y base64 inválida antes de Gemini', async () => {
  await withServer({ fetchImpl: async () => { assert.fail('no debe llamar al proveedor'); } }, async (server) => {
    for (const body of [{ ...input, studentName: 'Nombre ficticio' }, { ...input, anonymousCropConfirmed: false }, { ...input, mimeType: 'image/jpeg' }, { ...input, imageBase64: 'not base64!' }, { ...input, questionCount: 0 }]) {
      const response = await server.call('POST', '/api/v1/mobile/scans/read', { token: teacher, body });
      assert.equal(response.status, 400);
      assert.equal(response.body.error.code, 'VALIDATION_ERROR');
    }
  });
});

test('sin clave no intenta procesar ni filtra configuración', async () => {
  await withServer({ config: { GEMINI_API_KEY: '' }, fetchImpl: async () => assert.fail('no debe llamar al proveedor') }, async (server) => {
    const response = await server.call('POST', '/api/v1/mobile/scans/read', { token: teacher, body: input });
    assert.equal(response.status, 503);
    assert.equal(response.body.error.code, 'SCAN_AI_UNAVAILABLE');
  });
});

test('respuesta duplicada, incompleta o inválida del proveedor no se acepta como resultado', async () => {
  for (const value of [{ answers: [result.answers[0]] }, { answers: [result.answers[0], result.answers[0]] }, { answers: [{ position: 1, optionLabel: 'E', confidence: .9 }, result.answers[1]] }, { answers: [{ position: 1, optionLabel: 'A', confidence: 2 }, result.answers[1]] }]) {
    await withServer({ fetchImpl: async () => providerResult(value) }, async (server) => {
      const response = await server.call('POST', '/api/v1/mobile/scans/read', { token: teacher, body: input });
      assert.equal(response.status, 502);
      assert.equal(response.body.error.code, 'SCAN_AI_INVALID_RESPONSE');
    });
  }
});

test('timeouts y errores externos devuelven mensajes seguros', async () => {
  await withServer({ timeoutMs: 10, fetchImpl: async () => new Promise(() => {}) }, async (server) => {
    const response = await server.call('POST', '/api/v1/mobile/scans/read', { token: teacher, body: input });
    assert.equal(response.status, 504);
    assert.equal(response.body.error.code, 'SCAN_AI_TIMEOUT');
  });
  await withServer({ fetchImpl: async () => { throw new Error('test-provider-key private upstream error'); } }, async (server) => {
    const response = await server.call('POST', '/api/v1/mobile/scans/read', { token: teacher, body: input });
    assert.equal(response.status, 502);
    assert.ok(!JSON.stringify(response.body).includes('test-provider-key'));
  });
});

test('rechaza truncamiento y texto que no sea JSON', async () => {
  for (const response of [providerResult(result, { finishReason: 'MAX_TOKENS' }), new Response(JSON.stringify({ candidates: [{ finishReason: 'STOP', content: { parts: [{ text: 'sin JSON' }] } }] }), { status: 200 })]) {
    await withServer({ fetchImpl: async () => response }, async (server) => {
      assert.equal((await server.call('POST', '/api/v1/mobile/scans/read', { token: teacher, body: input })).status, 502);
    });
  }
});

test('valida tamaño de imagen y ordena ordinales en dominio puro', () => {
  assert.throws(() => parseScanInput({ ...input, imageBase64: 'A'.repeat(Math.ceil(MAX_SCAN_IMAGE_BYTES / 3) * 4 + 4) }));
  assert.deepEqual(parseScanReading({ answers: [...result.answers].reverse() }, 2).answers, result.answers);
});

test('el límite ampliado sólo aplica al escaneo; el resto de la API sigue en 100 KB', async () => {
  const bytes = Buffer.alloc(110_000);
  Buffer.from(png, 'base64').copy(bytes);
  const body = { ...input, imageBase64: bytes.toString('base64') };
  await withServer({}, async (server) => {
    assert.equal((await server.call('POST', '/api/v1/mobile/scans/read', { token: teacher, body })).status, 200);
    assert.equal((await server.call('POST', '/api/v1/auth/login', { body })).status, 413);
  });
});
