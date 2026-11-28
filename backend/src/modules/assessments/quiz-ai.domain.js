/**
 * Módulo assessments — Capa 3 (Dominio): borradores de cuestionario con IA. Funciones puras sin I/O.
 *
 * Privacidad (AGENTS.md §3, Eje 2): a la IA solo le llegan grado, habilidad y el texto de la docente.
 * Nunca nombres de alumnos, `internal_folio`, `groupId` ni el nombre del grupo.
 */
import { DomainError } from '../../shared/errors/DomainError.js';
import { isSkillInGrade } from '../curriculum/curriculum.domain.js';
import {
  MAX_HINT_LENGTH,
  MAX_OPTION_TEXT_LENGTH,
  MAX_PROMPT_LENGTH,
  MAX_TITLE_LENGTH,
  MIN_QUESTIONS_PER_SKILL,
  SKILL_CODES,
  findHintsRevealingAnswer,
  hasDuplicateOptions,
  validateQuestion,
} from './assessments.domain.js';
import { VISUAL_THEMES, parseQuestionVisual } from './question-visual.domain.js';

export const AI_QUESTION_COUNT = Object.freeze({ min: 3, max: 8, default: 5 });
export const AI_INPUT_LIMITS = Object.freeze({ topic: 120, objective: 300, learnings: 5, learning: 200 });

/** Nombre de la habilidad para el prompt (sin consultar la base). */
export const SKILL_NAMES = Object.freeze({
  fractions: 'Fracciones',
  multiplication: 'Multiplicación',
  place_value: 'Valor posicional',
  problem_solving: 'Resolución de problemas',
  reading_comprehension: 'Comprensión lectora',
});

/**
 * Errores típicos válidos por habilidad: los mismos que usa el banco del seed
 * (`db/seed/questions.generator.js`; una prueba verifica que coincidan). No se importa de `db/seed`.
 */
export const ERROR_TAG_CATALOG = Object.freeze({
  fractions: Object.freeze([
    'adds_denominators', 'adds_same_number', 'counts_unshaded', 'inverts_fraction', 'keeps_larger_denominator',
    'keeps_smaller_denominator', 'multiplies_only_denominator', 'multiplies_only_numerator', 'no_common_denominator',
    'no_equivalent_numerators', 'part_to_part',
  ]),
  multiplication: Object.freeze([
    'adds_instead_of_multiplying', 'forgets_place_shift', 'ignores_decimal_point', 'misplaces_decimal_point',
    'multiplies_instead_of_dividing', 'multiplies_only_units', 'neighbor_fact_down', 'neighbor_fact_up',
    'one_group_extra', 'one_group_missing',
  ]),
  place_value: Object.freeze(['face_value', 'place_shift_down', 'place_shift_up', 'whole_number']),
  problem_solving: Object.freeze([
    'counting_error', 'forgets_an_item', 'ignores_quantity', 'regrouping_error', 'stops_at_first_step',
    'uses_irrelevant_data', 'wrong_operation',
  ]),
  reading_comprehension: Object.freeze([
    'confuses_characters', 'context_vocabulary', 'detail_as_main_idea', 'literal_misread', 'off_topic',
    'prior_knowledge_over_text', 'unsupported_inference',
  ]),
});

const invalid = (message, details) => new DomainError('VALIDATION_ERROR', message, details);
const cleanText = (value) => (typeof value === 'string' ? value.trim().replace(/\s+/g, ' ') : '');
const normalize = (text) =>
  String(text).normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().replace(/\s+/g, ' ').trim();

function boundedText(value, max, { field, label, required = false }) {
  if (value !== undefined && value !== null && typeof value !== 'string') throw invalid(`Revisa ${label}.`, { field });
  const text = cleanText(value ?? '');
  if (required && !text) throw invalid(`Escribe ${label}.`, { field });
  if (text.length > max) throw invalid(`${label[0].toUpperCase()}${label.slice(1)} no puede superar ${max} caracteres.`, { field, max });
  return text;
}

/**
 * Cuerpo de `POST /assessments/quizzes/ai-drafts`.
 * @returns {{ groupId: unknown, skillCode: string, topic: string, objective: string, expectedLearnings: string[], questionCount: number }}
 */
export function parseAiDraftRequest(body, { maxQuestions = AI_QUESTION_COUNT.max } = {}) {
  if (!body || typeof body !== 'object' || Array.isArray(body)) throw invalid('Faltan los datos para el borrador.');
  if (typeof body.skillCode !== 'string' || !SKILL_CODES.includes(body.skillCode)) {
    throw invalid('Elige una habilidad válida.', { field: 'skillCode', allowed: SKILL_CODES });
  }
  const topic = boundedText(body.topic, AI_INPUT_LIMITS.topic, { field: 'topic', label: 'el tema', required: true });
  const objective = boundedText(body.objective, AI_INPUT_LIMITS.objective, { field: 'objective', label: 'el objetivo' });

  const rawLearnings = body.expectedLearnings ?? [];
  if (!Array.isArray(rawLearnings) || rawLearnings.length > AI_INPUT_LIMITS.learnings) {
    throw invalid(`Escribe hasta ${AI_INPUT_LIMITS.learnings} aprendizajes esperados.`, { field: 'expectedLearnings' });
  }
  const expectedLearnings = rawLearnings
    .map((l) => boundedText(l, AI_INPUT_LIMITS.learning, { field: 'expectedLearnings', label: 'cada aprendizaje esperado' }))
    .filter(Boolean);

  const max = Math.min(AI_QUESTION_COUNT.max, maxQuestions);
  const questionCount = body.questionCount === undefined ? Math.min(AI_QUESTION_COUNT.default, max) : body.questionCount;
  if (!Number.isInteger(questionCount) || questionCount < AI_QUESTION_COUNT.min || questionCount > max) {
    throw invalid(`Pide de ${AI_QUESTION_COUNT.min} a ${max} preguntas.`, { field: 'questionCount', min: AI_QUESTION_COUNT.min, max });
  }
  return { groupId: body.groupId, skillCode: body.skillCode, topic, objective, expectedLearnings, questionCount };
}

/** La habilidad debe corresponder al grado del grupo (→ 422 `SKILL_NOT_IN_GRADE`). */
export function assertSkillInGrade(skillCode, grade) {
  if (!isSkillInGrade(skillCode, grade)) {
    throw new DomainError('SKILL_NOT_IN_GRADE', `${SKILL_NAMES[skillCode]} no se trabaja en ${grade}.º grado.`, { skillCode, grade });
  }
}

const FOLIO_PATTERN = /\bAXI-[A-Z0-9]{8}\b/i;
const wordPattern = (phrase) => new RegExp(`(^|[^\\p{L}\\p{N}])${phrase.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}($|[^\\p{L}\\p{N}])`, 'u');

/**
 * Rechaza el texto de la docente si trae un folio o el nombre de un alumno de su escuela
 * (→ 422 `PERSONAL_DATA_DETECTED`). Se compara en el servidor; los nombres nunca salen a la API.
 *
 * shortcut: compara "primer nombre + primer apellido" y el nombre completo; un nombre de pila suelo
 * ("Ana reparte…") no se detecta para no rechazar nombres ficticios comunes. Revisar si hay quejas.
 *
 * @param {string[]} texts Tema, objetivo y aprendizajes.
 * @param {Array<{ first_names: string, last_names: string }>} students Alumnos de la escuela.
 */
export function assertNoPersonalData(texts, students) {
  const haystack = normalize(texts.join(' \n '));
  if (FOLIO_PATTERN.test(haystack)) {
    throw new DomainError('PERSONAL_DATA_DETECTED', 'Quita el folio del alumno: la IA no debe recibir datos de tus alumnos.', { kind: 'folio' });
  }
  for (const s of students) {
    const first = normalize(s.first_names).split(' ')[0];
    const last = normalize(s.last_names).split(' ')[0];
    const candidates = [`${first} ${last}`, normalize(`${s.first_names} ${s.last_names}`)];
    if (first && last && candidates.some((c) => wordPattern(c).test(haystack))) {
      throw new DomainError(
        'PERSONAL_DATA_DETECTED',
        'Quita el nombre del alumno: la IA no debe recibir datos de tus alumnos. Usa nombres inventados.',
        { kind: 'student_name' },
      );
    }
  }
}

const THEMES = [...new Set(Object.values(VISUAL_THEMES).flat())];

/**
 * Esquema de salida estructurada. La API no admite `minItems`/`maxItems`/`minLength`/`minimum`:
 * los conteos se validan en `classifyAiQuestion`. Misma forma que el generador del seed.
 */
export const QUIZ_DRAFT_SCHEMA = Object.freeze({
  type: 'object',
  additionalProperties: false,
  required: ['title', 'questions'],
  properties: {
    title: { type: 'string' },
    questions: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: false,
        required: ['prompt', 'correct', 'distractors', 'hints', 'visual'],
        properties: {
          prompt: { type: 'string' },
          correct: { type: 'string' },
          distractors: {
            type: 'array',
            items: {
              type: 'object',
              additionalProperties: false,
              required: ['text', 'error_tag', 'error_explanation'],
              properties: {
                text: { type: 'string' },
                error_tag: { type: 'string' },
                error_explanation: { type: 'string' },
              },
            },
          },
          hints: { type: 'array', items: { type: 'string' } },
          visual: {
            anyOf: [
              { type: 'null' },
              {
                type: 'object',
                additionalProperties: false,
                required: ['type', 'theme', 'parts', 'shaded'],
                properties: {
                  type: { type: 'string', enum: Object.keys(VISUAL_THEMES) },
                  theme: { type: 'string', enum: THEMES },
                  parts: { type: 'integer' },
                  shaded: { type: 'integer' },
                },
              },
            ],
          },
        },
      },
    },
  },
});

const SYSTEM_PROMPT = `Eres especialista en evaluación diagnóstica de primaria en México (Plan de Estudio 2022 de la SEP).
Redactas reactivos de opción múltiple para que una docente los revise antes de usarlos con su grupo.

Cada reactivo:
- Un enunciado claro, en español de México, adecuado al grado. Si usas personas, que sean nombres inventados.
- Una respuesta correcta ("correct") y exactamente 3 distractores. Los 4 textos deben ser distintos.
- Cada distractor representa un error típico real: "error_tag" debe ser uno del catálogo que se te da,
  y "error_explanation" explica en una frase qué pensó el alumno para llegar ahí (para la docente).
- Exactamente 3 pistas graduadas ("hints"):
  1. Nivel 1: orienta qué observar o qué preguntarse.
  2. Nivel 2: acerca un paso del procedimiento o del concepto.
  3. Nivel 3: muestra un ejemplo parecido, resuelto, con OTROS números y otro resultado distinto
     a la respuesta correcta (si la respuesta es 1/4, el ejemplo no puede dar 1/4 ni "un cuarto").
  Ninguna pista puede decir, contener ni dejar deducir directamente la respuesta correcta, ni en número
  ni en palabras. Tampoco la nombres para decir que el ejemplo es distinto ("un número distinto al medio").
- "visual": solo en Fracciones y solo si el dibujo ES la pregunta (p. ej. "¿qué fracción está pintada?").
  Formato { type: "fraction_bar" | "fraction_circle", theme, parts (2 a 12), shaded (0 a parts) };
  theme de fraction_bar: "plain" o "chocolate"; de fraction_circle: "pizza" o "pastel".
  Nunca pongas dibujo en comparación o equivalencia, porque delataría la respuesta. En otro caso usa null.

Tono motivador y respetuoso. Prohibido usar palabras punitivas o estigmatizantes como "reprobado", "malo",
"deficiente" o "bajo". El título del cuestionario es breve (máximo 80 caracteres).`;

/**
 * Prompt de sistema fijo y mensaje de usuario con SOLO grado, habilidad y el texto de la docente.
 * @param {{ grade: number, skillCode: string, topic: string, objective: string, expectedLearnings: string[], questionCount: number }} input
 */
export function buildQuizPrompt({ grade, skillCode, topic, objective, expectedLearnings, questionCount }) {
  const lines = [
    `Grado: ${grade}.º de primaria`,
    `Habilidad: ${SKILL_NAMES[skillCode]}`,
    `Tema: ${topic}`,
    objective ? `Objetivo: ${objective}` : null,
    expectedLearnings.length ? `Aprendizajes esperados:\n${expectedLearnings.map((l) => `- ${l}`).join('\n')}` : null,
    `Catálogo de error_tag válidos: ${ERROR_TAG_CATALOG[skillCode].join(', ')}`,
    `Genera ${questionCount} reactivos.`,
  ];
  return { system: SYSTEM_PROMPT, user: lines.filter(Boolean).join('\n') };
}

/**
 * Pasa un reactivo de la IA a la forma del constructor, con la correcta en una posición al azar.
 * @param {object} raw Reactivo con la forma de `QUIZ_DRAFT_SCHEMA`.
 * @param {() => number} [random]
 */
export function normalizeAiQuestion(raw, random = Math.random) {
  const options = [
    { text: cleanText(raw?.correct), isCorrect: true, errorTag: null, errorExplanation: null },
    ...(Array.isArray(raw?.distractors) ? raw.distractors : []).map((d) => ({
      text: cleanText(d?.text),
      isCorrect: false,
      errorTag: cleanText(d?.error_tag) || null,
      errorExplanation: cleanText(d?.error_explanation) || null,
    })),
  ];
  // Fisher–Yates: la IA tiende a poner la correcta siempre en la misma posición.
  for (let i = options.length - 1; i > 0; i -= 1) {
    const j = Math.floor(random() * (i + 1));
    [options[i], options[j]] = [options[j], options[i]];
  }
  return {
    questionType: 'multiple_choice',
    prompt: cleanText(raw?.prompt),
    options: options.map((o, idx) => ({ label: 'ABCD'[idx] ?? '?', ...o })),
    hints: (Array.isArray(raw?.hints) ? raw.hints : []).map(cleanText),
    visual: raw?.visual ?? null,
  };
}

/**
 * Decide si un reactivo normalizado se usa, se marca para revisión o se descarta.
 * @returns {{ status: 'ok' | 'needs_review' | 'discarded', problems: string[], question: object }}
 */
export function classifyAiQuestion(question, { skillCode }) {
  const discard = (problem) => ({ status: 'discarded', problems: [problem], question });
  const distractors = question.options.filter((o) => !o.isCorrect);
  if (distractors.length !== 3) return discard('NOT_THREE_DISTRACTORS');
  if (!question.prompt || question.options.some((o) => !o.text)) return discard('MISSING_FIELDS');
  if (hasDuplicateOptions(question.options.map((o) => o.text))) return discard('DUPLICATE_OPTIONS');
  if (
    question.prompt.length > MAX_PROMPT_LENGTH ||
    question.options.some((o) => o.text.length > MAX_OPTION_TEXT_LENGTH || (o.errorExplanation ?? '').length > MAX_HINT_LENGTH) ||
    question.hints.some((h) => h.length > MAX_HINT_LENGTH)
  ) {
    return discard('TOO_LONG');
  }

  const structural = validateQuestion({
    hints: question.hints,
    options: question.options.map((o) => ({
      text: o.text,
      is_correct: o.isCorrect,
      error_tag: o.errorTag,
      error_explanation: o.errorExplanation,
    })),
  }).filter((p) => p !== 'HINT_REVEALS_ANSWER');
  if (structural.length > 0) return discard(structural[0]);

  const problems = [];
  const correct = question.options.find((o) => o.isCorrect);
  // Solo coincidencias literales ("la mitad" con respuesta 1/2 no se ve): por eso la docente revisa.
  if (findHintsRevealingAnswer(question.hints, correct.text).length > 0) problems.push('HINT_REVEALS_ANSWER');

  let visual = null;
  if (question.visual !== null && question.visual !== undefined) {
    visual = skillCode === 'fractions' ? parseQuestionVisual(question.visual) : null;
    if (!visual) problems.push('VISUAL_REMOVED');
  }
  const catalog = ERROR_TAG_CATALOG[skillCode] ?? [];
  if (distractors.some((o) => !catalog.includes(o.errorTag))) problems.push('UNKNOWN_ERROR_TAG');

  return { status: problems.length ? 'needs_review' : 'ok', problems, question: { ...question, visual } };
}

/**
 * Arma la respuesta del endpoint a partir de la salida de la IA.
 * @param {{ title?: string, questions?: object[] }} output
 * @param {{ grade: number, skillCode: string, topic: string, questionCount: number }} input
 * @param {{ random?: () => number, uid?: () => string }} [deps]
 */
export function buildAiDraft(output, input, { random = Math.random, uid } = {}) {
  const raw = Array.isArray(output?.questions) ? output.questions.slice(0, input.questionCount) : [];
  const classified = raw.map((q) => classifyAiQuestion(normalizeAiQuestion(q, random), input));
  const kept = classified.filter((c) => c.status !== 'discarded');
  const title = (cleanText(output?.title) || input.topic).slice(0, MAX_TITLE_LENGTH);
  return {
    data: {
      title,
      grade: input.grade,
      skillCode: input.skillCode,
      aiAssisted: true,
      questions: kept.map((c, idx) => ({
        uid: uid ? uid() : `ai-${idx + 1}`,
        ...c.question,
        review: { status: c.status, problems: c.problems },
      })),
    },
    meta: {
      requested: input.questionCount,
      usable: kept.length,
      flagged: kept.filter((c) => c.status === 'needs_review').length,
      discarded: input.questionCount - kept.length,
      belowMinimum: kept.length < MIN_QUESTIONS_PER_SKILL,
    },
  };
}
