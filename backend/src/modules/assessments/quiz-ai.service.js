/**
 * Módulo assessments — Capa 2 (Aplicación): borradores de cuestionario con IA.
 * Genera, valida y devuelve. **No escribe en SQLite**: guarda el `POST/PATCH /assessments/quizzes` de siempre.
 */
import { randomUUID } from 'node:crypto';
import { HttpError } from '../../shared/errors/HttpError.js';
import { AiClientError } from '../../shared/ai/AiClientError.js';
import { createGroupAccess } from '../groups/groups.access.js';
import {
  QUIZ_DRAFT_SCHEMA,
  assertNoPersonalData,
  assertSkillInGrade,
  buildAiDraft,
  buildQuizPrompt,
  parseAiDraftRequest,
} from './quiz-ai.domain.js';

const MAX_TOKENS = 16_000; // el razonamiento del modelo también cuenta contra este tope

const AI_DISABLED = () =>
  new HttpError(503, 'AI_DISABLED', 'La generación con IA no está configurada en este servidor.');
const AI_TIMEOUT = () =>
  new HttpError(504, 'AI_TIMEOUT', 'La IA tardó demasiado. Intenta con menos preguntas.');
const AI_UPSTREAM = () =>
  new HttpError(502, 'AI_UPSTREAM_ERROR', 'La IA no pudo preparar el borrador. Inténtalo de nuevo en un momento.');

/**
 * @param {{
 *   aiClient: null | { generateStructured: Function },
 *   config: { timeoutMs: number, maxQuestions: number },
 *   repository: ReturnType<import('./assessments.repository.js').createAssessmentsRepository>,
 *   groupsRepository: ReturnType<import('../groups/groups.repository.js').createGroupsRepository>,
 *   logger?: Pick<Console, 'error'>,
 * }} deps
 */
export function createQuizAiService({ aiClient, config, repository, groupsRepository, logger = console }) {
  const { findOwnGroup } = createGroupAccess(groupsRepository);
  const inProgress = new Set();

  return {
    getStatus(remainingThisHour) {
      return { enabled: Boolean(aiClient), maxQuestions: config.maxQuestions, remainingThisHour };
    },

    async createDraft(auth, body, { signal } = {}) {
      if (!aiClient) throw AI_DISABLED();
      const input = parseAiDraftRequest(body, { maxQuestions: config.maxQuestions });
      const group = findOwnGroup(auth, input.groupId);
      assertSkillInGrade(input.skillCode, group.grade);
      assertNoPersonalData(
        [input.topic, input.objective, ...input.expectedLearnings],
        repository.listStudentNamesOfSchool(group.school_id),
      );

      const teacherId = String(auth.sub);
      if (inProgress.has(teacherId)) {
        throw new HttpError(409, 'AI_DRAFT_IN_PROGRESS', 'Ya estás generando un borrador. Espera a que termine.');
      }
      inProgress.add(teacherId);

      // Tiempo de espera propio además del del SDK, para que un proveedor colgado nunca retenga la petición.
      const timeout = AbortSignal.timeout(config.timeoutMs);
      const combined = signal ? AbortSignal.any([signal, timeout]) : timeout;
      try {
        // Solo grado, habilidad y el texto de la docente (nada del grupo ni de los alumnos).
        const prompt = buildQuizPrompt({ ...input, grade: group.grade });
        let result;
        try {
          result = await aiClient.generateStructured({ ...prompt, schema: QUIZ_DRAFT_SCHEMA, maxTokens: MAX_TOKENS, signal: combined });
        } catch (error) {
          if (timeout.aborted || (error instanceof AiClientError && error.kind === 'timeout')) throw AI_TIMEOUT();
          if (error instanceof AiClientError && error.kind === 'rate_limited') {
            throw new HttpError(429, 'AI_RATE_LIMITED', 'El servicio de IA está ocupado. Intenta más tarde.', {
              retryAfterSeconds: error.retryAfterSeconds,
            });
          }
          if (error instanceof AiClientError && error.kind === 'aborted') {
            throw new HttpError(499, 'AI_CANCELLED', 'Generación cancelada.');
          }
          if (!(error instanceof AiClientError)) logger.error(error);
          throw AI_UPSTREAM();
        }
        if (timeout.aborted) throw AI_TIMEOUT();
        if (result?.stopReason !== 'end_turn' || !result.output) throw AI_UPSTREAM();

        const draft = buildAiDraft(result.output, { ...input, grade: group.grade }, { uid: randomUUID });
        return { ...draft, meta: { ...draft.meta, usage: result.usage } };
      } finally {
        inProgress.delete(teacherId);
      }
    },
  };
}
