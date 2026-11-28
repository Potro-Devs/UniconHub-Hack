import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createApp } from '../src/app.js';
import { openDatabase } from '../src/config/database.js';
import { runMigrations } from '../src/db/migrate.js';
import { runSeed } from '../src/db/seed.js';
import { configWith, silentLogger, startServer, tokenFor } from './helpers.js';

test('un reintento de captura reproduce el recibo sin duplicar respuestas ni cortes', async () => {
  const db = openDatabase(':memory:'); runMigrations(db); runSeed(db);
  const assignment = db.prepare("SELECT a.id, g.teacher_id, g.school_id, g.id AS group_id FROM assignments a JOIN groups g ON g.id = a.group_id WHERE a.modality = 'paper' ORDER BY a.id LIMIT 1").get();
  const target = db.prepare("SELECT student_id FROM assignment_targets WHERE assignment_id = ? AND status = 'pending' ORDER BY id LIMIT 1").get(assignment.id);
  const questions = db.prepare('SELECT aq.question_id, o.id FROM assignment_questions aq JOIN question_options o ON o.question_id = aq.question_id AND o.is_correct = 1 WHERE aq.assignment_id = ? ORDER BY aq.position').all(assignment.id);
  const teacher = tokenFor({ sub: String(assignment.teacher_id), role: 'teacher', schoolId: assignment.school_id });
  const server = await startServer(createApp({ db, config: configWith(), logger: silentLogger }));
  const url = `${server.base}/api/v1/paper/assignments/${assignment.id}/capture/${target.student_id}`;
  const body = { answers: Object.fromEntries(questions.map((q) => [q.question_id, q.id])), supportUsed: true };
  const deliver = (value, token = teacher) => fetch(url, { method: 'POST', headers: { 'content-type': 'application/json', authorization: `Bearer ${token}`, 'Idempotency-Key': 'phone-paper-001' }, body: JSON.stringify(value) });
  try {
    const first = await deliver(body); assert.equal(first.status, 200);
    const firstBody = await first.json();
    const responseCount = db.prepare('SELECT count(*) AS n FROM student_responses').get().n;
    const cutCount = db.prepare('SELECT count(*) AS n FROM skill_mastery_history').get().n;
    const replay = await deliver({ supportUsed: true, answers: body.answers });
    assert.equal(replay.status, 200); assert.equal(replay.headers.get('Idempotency-Replayed'), 'true');
    assert.deepEqual(await replay.json(), firstBody);
    assert.equal(db.prepare('SELECT count(*) AS n FROM student_responses').get().n, responseCount);
    assert.equal(db.prepare('SELECT count(*) AS n FROM skill_mastery_history').get().n, cutCount);
    const changed = await deliver({ ...body, supportUsed: false });
    assert.equal(changed.status, 409); assert.equal((await changed.json()).error.code, 'IDEMPOTENCY_CONFLICT');
    const otherTeacher = tokenFor({ sub: '99999', role: 'teacher', schoolId: assignment.school_id });
    assert.equal((await deliver(body, otherTeacher)).status, 404);
    const student = tokenFor({ sub: String(target.student_id), role: 'student', schoolId: assignment.school_id, groupId: assignment.group_id });
    assert.equal((await deliver(body, student)).status, 403);
  } finally { await server.close(); db.close(); }
});
