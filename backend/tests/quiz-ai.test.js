/**
 * Borradores de cuestionario con IA. Ninguna prueba llama a la API real ni importa `@anthropic-ai/sdk`:
 * se inyecta un cliente falso en `createApp({ aiClient })`.
 */
import assert from 'node:assert/strict';
import { afterEach, beforeEach, describe, test } from 'node:test';
import { createApp } from '../src/app.js';
import { openDatabase } from '../src/config/database.js';
import { runMigrations } from '../src/db/migrate.js';
import { createRng } from '../src/db/seed/random.js';
import { generateQuestionBank } from '../src/db/seed/questions.generator.js';
import { AiClientError } from '../src/shared/ai/AiClientError.js';
import { createClaudeClient } from '../src/shared/ai/claude.client.js';
import { createGeminiClient } from '../src/shared/ai/gemini.client.js';
import { loadConfig } from '../src/config/env.js';
import { ERROR_TAG_CATALOG, buildAiDraft, buildQuizPrompt } from '../src/modules/assessments/quiz-ai.domain.js';
import { configWith, silentLogger, startServer, tokenFor } from './helpers.js';

function fixtures() {
  const db = openDatabase(':memory:');
  runMigrations(db);
  const id = (sql, ...p) => Number(db.prepare(sql).run(...p).lastInsertRowid);
  const school = id("INSERT INTO schools (name) VALUES ('Escuela IA')");
  const teacher = id("INSERT INTO users (school_id, email, password_hash, full_name, role) VALUES (?, 'ia@escuela.test', 'hash', 'Mtra. Ia', 'teacher')", school);
  const other = id("INSERT INTO users (school_id, email, password_hash, full_name, role) VALUES (?, 'otra@escuela.test', 'hash', 'Mtra. Otra', 'teacher')", school);
  const group3 = id("INSERT INTO groups (school_id, teacher_id, grade, section, school_year, join_code) VALUES (?, ?, 3, 'B', '2026-2027', 'IAIA3B')", school, teacher);
  const group1 = id("INSERT INTO groups (school_id, teacher_id, grade, section, school_year, join_code) VALUES (?, ?, 1, 'A', '2026-2027', 'IAIA1A')", school, teacher);
  id("INSERT INTO students (school_id, internal_folio, first_names, last_names, initials, avatar_color) VALUES (?, 'AXI-IAIA0001', 'Mariana Sofía', 'Pérez Gómez', 'MP', '#F4B6C2')", school);
  for (const [code, name] of [['fractions', 'Fracciones'], ['multiplication', 'Multiplicación'], ['place_value', 'Valor posicional'], ['problem_solving', 'Resolución de problemas'], ['reading_comprehension', 'Comprensión lectora']]) {
    id('INSERT INTO skills (code, name) VALUES (?, ?)', code, name);
  }
  const token = (sub) => tokenFor({ sub: String(sub), role: 'teacher', schoolId: school });
  return { db, group3, group1, tokens: { teacher: token(teacher), other: token(other) } };
}

const goodQuestion = (n) => ({
  prompt: `Una pizza se partió en 4 rebanadas iguales y Leo comió ${n}. ¿Qué fracción comió?`,
  correct: `${n}/4`,
  distractors: [
    { text: `4/${n}`, error_tag: 'inverts_fraction', error_explanation: 'Invierte numerador y denominador.' },
    { text: `${4 - n}/4`, error_tag: 'counts_unshaded', error_explanation: 'Cuenta las rebanadas que quedaron.' },
    { text: `${n}/${4 - n}`, error_tag: 'part_to_part', error_explanation: 'Compara parte con parte.' },
  ],
  hints: ['Cuenta cuántas rebanadas tiene la pizza entera.', 'El total de rebanadas va abajo.', 'Si de 6 rebanadas comes 2, comiste 2/6.'],
  visual: { type: 'fraction_circle', theme: 'pizza', parts: 4, shaded: n },
});

const FIXTURE = {
  title: 'Fracciones con pizzas',
  questions: [
    goodQuestion(1),
    { ...goodQuestion(3), hints: ['Fíjate bien.', 'La respuesta es 3/4.', 'Ejemplo: 2/6.'] }, // revela → needs_review
    { ...goodQuestion(2), distractors: [goodQuestion(2).distractors[0], goodQuestion(2).distractors[0], goodQuestion(2).distractors[2]] }, // repetidas → descartado
    { ...goodQuestion(1), prompt: '¿Qué fracción ves?', visual: { type: 'fraction_circle', theme: 'pizza', parts: 40, shaded: 1 } }, // gráfico inválido
    { ...goodQuestion(1), prompt: 'Otra pregunta de fracciones', distractors: goodQuestion(1).distractors.map((d) => ({ ...d, error_tag: 'inventado' })) },
  ],
};

const fakeClient = (impl) => {
  const calls = [];
  return { calls, generateStructured: async (req) => { calls.push(req); return impl(req); } };
};
const okClient = () => fakeClient(() => ({ output: FIXTURE, usage: { inputTokens: 10, outputTokens: 20 }, stopReason: 'end_turn' }));

const body = (fx, extra = {}) => ({ groupId: fx.group3, skillCode: 'fractions', topic: 'Fracciones con pizzas', objective: 'Reconocer fracciones', expectedLearnings: ['Identifica medios y cuartos'], questionCount: 5, ...extra });

describe('borradores de cuestionario con IA', () => {
  let fx;
  let api;
  const start = async (aiClient, env = {}) => {
    api = await startServer(createApp({ db: fx.db, config: configWith(env), logger: silentLogger, aiClient }));
  };
  beforeEach(() => { fx = fixtures(); });
  afterEach(async () => { await api?.close(); api = null; fx.db.close(); });

  test('sin llave: el cliente es null, status deshabilitado y POST → 503', async () => {
    assert.equal(createClaudeClient({ apiKey: '', model: 'x', timeoutMs: 1 }), null);
    assert.equal(configWith().ai.apiKey, null);
    await start(null);
    const status = await api.call('GET', '/api/v1/assessments/quizzes/ai-drafts/status', { token: fx.tokens.teacher });
    assert.equal(status.status, 200);
    assert.deepEqual(status.body.data, { enabled: false, maxQuestions: 8, remainingThisHour: 10 });
    assert.ok(!JSON.stringify(status.body).includes('claude'), 'no expone el modelo');
    const res = await api.call('POST', '/api/v1/assessments/quizzes/ai-drafts', { token: fx.tokens.teacher, body: body(fx) });
    assert.equal(res.status, 503);
    assert.equal(res.body.error.code, 'AI_DISABLED');
  });

  test('clasifica: descarta repetidas, marca pista reveladora, gráfico inválido y error_tag fuera de catálogo', async () => {
    const client = okClient();
    await start(client);
    const res = await api.call('POST', '/api/v1/assessments/quizzes/ai-drafts', { token: fx.tokens.teacher, body: body(fx) });
    assert.equal(res.status, 200);
    const { data, meta } = res.body;
    assert.equal(data.grade, 3);
    assert.equal(data.aiAssisted, true);
    assert.deepEqual({ ...meta, usage: undefined }, { requested: 5, usable: 4, flagged: 3, discarded: 1, belowMinimum: false, usage: undefined });
    assert.deepEqual(meta.usage, { inputTokens: 10, outputTokens: 20 });
    const [ok, reveals, badVisual, badTag] = data.questions;
    assert.deepEqual(ok.review, { status: 'ok', problems: [] });
    assert.deepEqual(ok.visual, { type: 'fraction_circle', theme: 'pizza', parts: 4, shaded: 1 });
    assert.equal(ok.options.length, 4);
    assert.equal(ok.options.filter((o) => o.isCorrect).length, 1);
    assert.ok(ok.options.filter((o) => !o.isCorrect).every((o) => o.errorTag && o.errorExplanation));
    assert.deepEqual(reveals.review.problems, ['HINT_REVEALS_ANSWER']);
    assert.deepEqual(badVisual.review.problems, ['VISUAL_REMOVED']);
    assert.equal(badVisual.visual, null);
    assert.deepEqual(badTag.review.problems, ['UNKNOWN_ERROR_TAG']);
    // Nada se guardó.
    assert.equal(fx.db.prepare('SELECT COUNT(*) AS n FROM quizzes').get().n, 0);
  });

  test('privacidad: el prompt no lleva nombres, folios, groupId ni el grupo; un nombre o folio → 422 sin llamar', async () => {
    const client = okClient();
    await start(client);
    await api.call('POST', '/api/v1/assessments/quizzes/ai-drafts', { token: fx.tokens.teacher, body: body(fx) });
    const { user, system } = client.calls[0];
    for (const forbidden of ['Mariana', 'Pérez', 'AXI-', '3.º B', 'IAIA3B', `"groupId"`]) {
      assert.ok(!user.includes(forbidden) && !system.includes(forbidden), `no debe incluir ${forbidden}`);
    }
    assert.match(user, /Grado: 3\.º/);

    for (const topic of ['Repaso para mariana perez', 'Fracciones de AXI-IAIA0001']) {
      const res = await api.call('POST', '/api/v1/assessments/quizzes/ai-drafts', { token: fx.tokens.teacher, body: body(fx, { topic }) });
      assert.equal(res.status, 422);
      assert.equal(res.body.error.code, 'PERSONAL_DATA_DETECTED');
      assert.ok(!JSON.stringify(res.body).toLowerCase().includes('mariana'));
    }
    assert.equal(client.calls.length, 1);
  });

  test('validación: grupo ajeno 404, habilidad fuera de grado 422, entrada inválida 400', async () => {
    await start(okClient());
    const post = (b, token = fx.tokens.teacher) => api.call('POST', '/api/v1/assessments/quizzes/ai-drafts', { token, body: b });
    assert.equal((await post(body(fx), fx.tokens.other)).status, 404);
    const inGrade = await post(body(fx, { groupId: fx.group1 }));
    assert.equal(inGrade.status, 422);
    assert.equal(inGrade.body.error.code, 'SKILL_NOT_IN_GRADE');
    assert.equal((await post(body(fx, { questionCount: 9 }))).status, 400);
    assert.equal((await post(body(fx, { topic: 'x'.repeat(121) }))).status, 400);
    assert.equal((await post(body(fx, { expectedLearnings: ['a', 'b', 'c', 'd', 'e', 'f'] }))).status, 400);
  });

  test('errores del proveedor: tiempo de espera → 504, refusal → 502', async () => {
    await start(fakeClient(() => { throw new AiClientError('timeout', 'x'); }));
    const timeout = await api.call('POST', '/api/v1/assessments/quizzes/ai-drafts', { token: fx.tokens.teacher, body: body(fx) });
    assert.equal(timeout.status, 504);
    assert.equal(timeout.body.error.code, 'AI_TIMEOUT');
    await api.close();

    await start(fakeClient(() => ({ output: null, usage: { inputTokens: 1, outputTokens: 0 }, stopReason: 'refusal' })));
    const refusal = await api.call('POST', '/api/v1/assessments/quizzes/ai-drafts', { token: fx.tokens.teacher, body: body(fx) });
    assert.equal(refusal.status, 502);
    assert.equal(refusal.body.error.code, 'AI_UPSTREAM_ERROR');
  });

  test('un proveedor colgado se corta con el tiempo de espera propio → 504', async () => {
    await start(fakeClient(({ signal }) => new Promise((_, reject) => signal.addEventListener('abort', () => reject(new Error('abort'))))), { AI_TIMEOUT_MS: '50' });
    const res = await api.call('POST', '/api/v1/assessments/quizzes/ai-drafts', { token: fx.tokens.teacher, body: body(fx) });
    assert.equal(res.status, 504);
  });

  test('cuota: la 11.ª llamada de la hora → 429 con retryAfterSeconds', async () => {
    await start(okClient());
    for (let i = 0; i < 10; i += 1) {
      assert.equal((await api.call('POST', '/api/v1/assessments/quizzes/ai-drafts', { token: fx.tokens.teacher, body: body(fx) })).status, 200);
    }
    const res = await api.call('POST', '/api/v1/assessments/quizzes/ai-drafts', { token: fx.tokens.teacher, body: body(fx) });
    assert.equal(res.status, 429);
    assert.equal(res.body.error.code, 'AI_RATE_LIMITED');
    assert.ok(res.body.error.details.retryAfterSeconds > 0);
    const status = await api.call('GET', '/api/v1/assessments/quizzes/ai-drafts/status', { token: fx.tokens.teacher });
    assert.equal(status.body.data.remainingThisHour, 0);
  });

  test('dos generaciones a la vez de la misma docente → 409', async () => {
    let release;
    const gate = new Promise((resolve) => { release = resolve; });
    await start(fakeClient(async () => { await gate; return { output: FIXTURE, usage: { inputTokens: 1, outputTokens: 1 }, stopReason: 'end_turn' }; }));
    const first = api.call('POST', '/api/v1/assessments/quizzes/ai-drafts', { token: fx.tokens.teacher, body: body(fx) });
    await new Promise((r) => setTimeout(r, 50));
    const second = await api.call('POST', '/api/v1/assessments/quizzes/ai-drafts', { token: fx.tokens.teacher, body: body(fx) });
    assert.equal(second.status, 409);
    assert.equal(second.body.error.code, 'AI_DRAFT_IN_PROGRESS');
    release();
    assert.equal((await first).status, 200);
  });

  test('guardar el borrador conserva 3 pistas, errorTag, gráfico y aiAssisted; pista reveladora → rechazada', async () => {
    await start(okClient());
    const draft = (await api.call('POST', '/api/v1/assessments/quizzes/ai-drafts', { token: fx.tokens.teacher, body: body(fx) })).body.data;
    const usable = [draft.questions[0], draft.questions[2], draft.questions[3]].map(({ uid, review, ...q }) => q);
    const payload = { title: draft.title, skillCode: 'fractions', grade: 3, aiAssisted: true, questions: usable };
    const saved = await api.call('POST', '/api/v1/assessments/quizzes', { token: fx.tokens.teacher, body: payload });
    assert.equal(saved.status, 201);
    const reopened = (await api.call('GET', `/api/v1/assessments/quizzes/${saved.body.data.id}`, { token: fx.tokens.teacher })).body.data;
    assert.equal(reopened.aiAssisted, true);
    assert.deepEqual(reopened.questions[0].hints, usable[0].hints);
    assert.equal(reopened.questions[0].hint, usable[0].hints[0]);
    assert.deepEqual(reopened.questions[0].visual, usable[0].visual);
    assert.deepEqual(
      reopened.questions[0].options.filter((o) => !o.isCorrect).map((o) => o.errorTag).sort(),
      usable[0].options.filter((o) => !o.isCorrect).map((o) => o.errorTag).sort(),
    );

    const revealing = { ...payload, questions: [...usable.slice(0, 2), { ...draft.questions[1], uid: undefined, review: undefined }] };
    const rejected = await api.call('POST', '/api/v1/assessments/quizzes', { token: fx.tokens.teacher, body: revealing });
    assert.equal(rejected.status, 422);
    assert.equal(rejected.body.error.code, 'HINT_REVEALS_ANSWER');
  });

  test('migración 012: un cuestionario viejo (1 pista, sin gráfico) sigue cargando', async () => {
    const teacherId = fx.db.prepare("SELECT id FROM users WHERE email = 'ia@escuela.test'").get().id;
    const quizId = Number(fx.db.prepare("INSERT INTO quizzes (school_id, created_by, origin_type, title, skill_id, grade) VALUES (1, ?, 'teacher', 'Viejo', 1, 3)").run(teacherId).lastInsertRowid);
    fx.db.prepare("INSERT INTO quiz_questions (quiz_id, position, question_type, prompt, options_json, correct_answer, hint) VALUES (?, 1, 'true_false', '¿1/2 es la mitad?', '[]', 'Verdadero', 'Piensa en dos partes')").run(quizId);
    await start(null);
    const res = await api.call('GET', `/api/v1/assessments/quizzes/${quizId}`, { token: fx.tokens.teacher });
    assert.equal(res.status, 200);
    assert.equal(res.body.data.aiAssisted, false);
    assert.deepEqual(res.body.data.questions[0].hints, ['Piensa en dos partes', '', '']);
    assert.equal(res.body.data.questions[0].visual, null);
  });
});

describe('proveedor de IA', () => {
  test('la llave de Gemini elige Gemini con su modelo estable; AI_PROVIDER manda; sin llave queda deshabilitado', () => {
    const gemini = loadConfig({ GEMINI_API_KEY: ' g-key ' }).ai;
    assert.deepEqual([gemini.provider, gemini.apiKey, gemini.model], ['gemini', 'g-key', 'gemini-3.5-flash-lite']);
    const claude = loadConfig({ ANTHROPIC_API_KEY: 'sk-ant-a-key' }).ai;
    assert.deepEqual([claude.provider, claude.model], ['claude', 'claude-opus-5-5']);
    const both = loadConfig({ GEMINI_API_KEY: 'g', ANTHROPIC_API_KEY: 'a' }).ai;
    assert.equal(both.provider, 'gemini');
    assert.equal(loadConfig({ GEMINI_API_KEY: 'g', ANTHROPIC_API_KEY: 'sk-ant-a', AI_PROVIDER: 'Claude' }).ai.apiKey, 'sk-ant-a');
    assert.equal(loadConfig({ GEMINI_API_KEY: 'g', AI_PROVIDER: 'toString' }).ai.provider, 'gemini');
    assert.equal(loadConfig({ GEMINI_API_KEY: 'g', AI_MODEL: 'gemini-3.6-flash' }).ai.model, 'gemini-3.6-flash');
    // Llave de Gemini pegada en ANTHROPIC_API_KEY con el AI_MODEL de Claude que traía el .env anterior.
    const misplaced = loadConfig({ ANTHROPIC_API_KEY: ' AQ.FakeGoogleKey ', AI_MODEL: 'claude-opus-5-5' }).ai;
    assert.deepEqual([misplaced.provider, misplaced.apiKey, misplaced.model], ['gemini', 'AQ.FakeGoogleKey', 'gemini-3.5-flash-lite']);
    assert.equal(loadConfig({ ANTHROPIC_API_KEY: 'sk-ant-fake', AI_MODEL: 'gemini-3.6-flash' }).ai.model, 'claude-opus-5-5');
    const none = loadConfig({ GEMINI_API_KEY: '  ' }).ai;
    assert.deepEqual([none.provider, none.apiKey], [null, null]);
    assert.equal(createGeminiClient({ apiKey: null, model: 'x' }), null);
    assert.equal(typeof createGeminiClient({ apiKey: 'g', model: 'x' }).generateStructured, 'function');
  });
});

describe('dominio de borradores con IA', () => {
  test('el catálogo de error_tag coincide con el del banco del seed', () => {
    const tags = {};
    for (let seed = 1; seed < 40; seed += 1) {
      for (const q of generateQuestionBank(createRng(seed))) {
        tags[q.skill] ??= new Set();
        q.distractors.forEach((d) => tags[q.skill].add(d.tag));
      }
    }
    for (const [skill, set] of Object.entries(tags)) {
      assert.deepEqual([...set].sort(), [...ERROR_TAG_CATALOG[skill]].sort(), skill);
    }
  });

  test('la correcta se baraja y menos de 3 usables marca belowMinimum', () => {
    const input = { grade: 3, skillCode: 'fractions', topic: 'Tema', questionCount: 3 };
    const positions = new Set();
    for (const r of [0, 0.3, 0.6, 0.99]) {
      const { data } = buildAiDraft({ title: '', questions: [goodQuestion(1)] }, input, { random: () => r });
      positions.add(data.questions[0].options.findIndex((o) => o.isCorrect));
    }
    assert.ok(positions.size > 1);
    const { data, meta } = buildAiDraft({ questions: [goodQuestion(1)] }, input);
    assert.equal(data.title, 'Tema');
    assert.equal(meta.belowMinimum, true);
    assert.equal(meta.discarded, 2);
  });

  test('el gráfico se quita fuera de fracciones', () => {
    const { data } = buildAiDraft({ questions: [{ ...goodQuestion(1), distractors: goodQuestion(1).distractors.map((d) => ({ ...d, error_tag: 'wrong_operation' })) }] }, { grade: 3, skillCode: 'problem_solving', topic: 'T', questionCount: 3 });
    assert.equal(data.questions[0].visual, null);
    assert.deepEqual(data.questions[0].review.problems, ['VISUAL_REMOVED']);
  });

  test('buildQuizPrompt solo lleva grado, habilidad y texto de la docente', () => {
    const { user } = buildQuizPrompt({ grade: 4, skillCode: 'multiplication', topic: 'Tablas', objective: '', expectedLearnings: [], questionCount: 5 });
    assert.match(user, /Grado: 4\.º/);
    assert.match(user, /Multiplicación/);
    assert.match(user, /neighbor_fact_up/);
    assert.doesNotMatch(user, /Objetivo/);
  });
});
