import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import {
  aiDraftErrorMessage,
  createEmptyQuizDraft,
  mapAiDraftToBuilderDraft,
  quizDetailToDraft,
  skillFitsGrade,
  validateQuizDraft,
} from '../src/features/assessments/assessments.logic.js';

const aiQuestion = (n, review = { status: 'ok', problems: [] }) => ({
  uid: `ai-${n}`,
  questionType: 'multiple_choice',
  prompt: `Pregunta ${n}`,
  options: [
    { label: 'A', text: `${n}/4`, isCorrect: true, errorTag: null, errorExplanation: null },
    { label: 'B', text: `4/${n}`, isCorrect: false, errorTag: 'inverts_fraction', errorExplanation: 'Invierte.' },
    { label: 'C', text: `${n}/5`, isCorrect: false, errorTag: 'adds_same_number', errorExplanation: 'Suma uno.' },
    { label: 'D', text: `${n}/9`, isCorrect: false, errorTag: 'part_to_part', errorExplanation: 'Parte con parte.' },
  ],
  hints: ['Observa.', 'Un paso.', 'Ejemplo: 2/6.'],
  visual: { type: 'fraction_bar', theme: 'plain', parts: 4, shaded: n },
  review,
});
const aiDraft = { title: 'Pizzas', grade: 3, skillCode: 'fractions', aiAssisted: true, questions: [aiQuestion(1), aiQuestion(2, { status: 'needs_review', problems: ['HINT_REVEALS_ANSWER'] }), aiQuestion(3)] };

describe('assessments.logic · borrador con IA', () => {
  test('reemplaza o agrega sin perder preguntas escritas, y marca las de revisión', () => {
    const current = { ...createEmptyQuizDraft(3), title: 'Mío' };
    current.questions[0].prompt = 'Mi pregunta';
    const replaced = mapAiDraftToBuilderDraft(current, aiDraft, 'replace');
    assert.equal(replaced.questions.length, 3);
    assert.equal(replaced.title, 'Mío');
    assert.equal(replaced.aiAssisted, true);
    assert.deepEqual(replaced.questions[1].review, { problems: ['HINT_REVEALS_ANSWER'] });
    assert.equal(replaced.questions[0].review, null);
    const appended = mapAiDraftToBuilderDraft(current, aiDraft, 'append');
    assert.equal(appended.questions.length, 4);
    assert.equal(appended.questions[0].prompt, 'Mi pregunta');
    const fresh = mapAiDraftToBuilderDraft(createEmptyQuizDraft(3), aiDraft, 'append');
    assert.equal(fresh.questions.length, 3, 'la pregunta vacía no se queda');
    assert.equal(fresh.title, 'Pizzas');
  });

  test('Guardar se bloquea con preguntas por revisar y sin «Revisé el contenido»; el payload lleva pistas, gráfico y error típico', () => {
    const draft = mapAiDraftToBuilderDraft(createEmptyQuizDraft(3), aiDraft, 'replace');
    assert.match(validateQuizDraft(draft).error, /pregunta 2/);
    draft.questions[1] = { ...draft.questions[1], review: null };
    assert.match(validateQuizDraft(draft).error, /Revisé el contenido/);
    draft.contentReviewed = true;
    const res = validateQuizDraft(draft);
    assert.equal(res.valid, true);
    assert.equal(res.payload.aiAssisted, true);
    const q = res.payload.questions[0];
    assert.deepEqual(q.hints, ['Observa.', 'Un paso.', 'Ejemplo: 2/6.']);
    assert.deepEqual(q.visual, { type: 'fraction_bar', theme: 'plain', parts: 4, shaded: 1 });
    assert.equal(q.options[1].errorTag, 'inverts_fraction');
    assert.equal(q.options[0].errorTag, null);
  });

  test('cuestionario viejo de una sola pista se abre con 3 niveles', () => {
    const draft = quizDetailToDraft({ id: 1, title: 'Viejo', skill: { code: 'fractions' }, grade: 3, questions: [{ questionType: 'fill_blank', prompt: 'P ___', correctAnswer: 'x', hint: 'Una pista' }] });
    assert.deepEqual(draft.questions[0].hints, ['Una pista', '', '']);
    assert.equal(draft.aiAssisted, false);
  });

  test('habilidad por grado y mensajes de error', () => {
    assert.equal(skillFitsGrade('fractions', 2), false);
    assert.equal(skillFitsGrade('fractions', 3), true);
    assert.equal(skillFitsGrade('place_value', 1), true);
    assert.match(aiDraftErrorMessage({ code: 'AI_RATE_LIMITED', details: { retryAfterSeconds: 700 } }), /12 min/);
    assert.match(aiDraftErrorMessage({ code: 'AI_TIMEOUT' }), /menos preguntas/);
    assert.match(aiDraftErrorMessage({ name: 'TimeoutError' }), /menos preguntas/);
  });
});
