import { apiClient } from '@/shared/api/client';

const AI_DRAFT_TIMEOUT_MS = 100_000;

/**
 * Cliente HTTP para Cuestionarios y constructor (`/api/v1/assessments/quizzes`).
 */
export const assessmentsApi = {
  listAssignments(groupId, options) {
    return apiClient.get(`/assessments/groups/${encodeURIComponent(groupId)}/assignments`, options);
  },

  createAssignment(groupId, payload, options) {
    return apiClient.post(`/assessments/groups/${encodeURIComponent(groupId)}/assignments`, payload, options);
  },

  listQuizzes({ groupId, origin } = {}, options) {
    const params = new URLSearchParams();
    if (groupId != null) params.set('groupId', String(groupId));
    if (origin && origin !== 'all') params.set('origin', origin);
    const qs = params.toString();
    return apiClient.get(`/assessments/quizzes${qs ? `?${qs}` : ''}`, options);
  },

  getQuiz(quizId, { groupId } = {}, options) {
    const qs = groupId != null ? `?groupId=${encodeURIComponent(String(groupId))}` : '';
    return apiClient.get(`/assessments/quizzes/${quizId}${qs}`, options);
  },

  createQuiz(payload, options) {
    return apiClient.post('/assessments/quizzes', payload, options);
  },

  updateQuiz(quizId, payload, options) {
    return apiClient.patch(`/assessments/quizzes/${quizId}`, payload, options);
  },

  /** `{ enabled, maxQuestions, remainingThisHour }`: nunca expone la llave ni el modelo. */
  getAiDraftStatus(options) {
    return apiClient.get('/assessments/quizzes/ai-drafts/status', options);
  },

  /**
   * Borrador con IA (no se guarda nada). Devuelve `{ data, meta }`. Espera hasta 100 s y se
   * puede cancelar con `signal`.
   */
  createAiDraft(body, { signal } = {}) {
    const timeout = AbortSignal.timeout(AI_DRAFT_TIMEOUT_MS);
    return apiClient.post('/assessments/quizzes/ai-drafts', body, {
      signal: signal ? AbortSignal.any([signal, timeout]) : timeout,
      withMeta: true,
    });
  },

  exportQuizPdf(quizId, { groupId } = {}, options) {
    const qs = groupId != null ? `?groupId=${encodeURIComponent(String(groupId))}` : '';
    return apiClient.download(`/assessments/quizzes/${quizId}/pdf${qs}`, options);
  },
};
