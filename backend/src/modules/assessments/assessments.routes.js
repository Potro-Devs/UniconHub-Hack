/**
 * Módulo assessments — Capa 1 (Presentación): rutas `/api/v1/assessments`.
 * Lectura: docente y director. Asignar: solo docente. Alumno: 403 en todo
 * (el portal del alumno usa `diagnostics`, que nunca expone la respuesta correcta).
 */
import { Router } from 'express';
import { withTransaction } from '../../config/database.js';
import { ROLES } from '../auth/auth.domain.js';
import { createRateLimit } from '../../shared/middleware/rateLimit.js';
import { createGroupsRepository } from '../groups/groups.repository.js';
import { createAssessmentsController } from './assessments.controller.js';
import { createAssessmentsRepository } from './assessments.repository.js';
import { createAssessmentsService } from './assessments.service.js';
import { createQuizAiService } from './quiz-ai.service.js';

/**
 * @param {{ db: import('node:sqlite').DatabaseSync, requireAuth: Function, aiClient?: object | null, config: { ai: object }, logger?: Console }} deps
 */
export function createAssessmentsRouter({ db, requireAuth, aiClient = null, config, logger }) {
  const repository = createAssessmentsRepository(db);
  const groupsRepository = createGroupsRepository(db);
  const service = createAssessmentsService({
    repository,
    groupsRepository,
    transaction: (fn) => withTransaction(db, fn),
  });
  const quizAi = createQuizAiService({ aiClient, config: config.ai, repository, groupsRepository, logger });
  // Cuota por docente (no por IP): va después de la autenticación para conocer `req.auth.sub`.
  const aiDraftLimit = createRateLimit({
    windowMs: 60 * 60 * 1000,
    max: config.ai.ratePerHour,
    key: (req) => String(req.auth.sub),
    code: 'AI_RATE_LIMITED',
    message: 'Ya usaste los borradores con IA de esta hora. Intenta más tarde o continúa a mano.',
  });
  const controller = createAssessmentsController(service, { quizAi, aiDraftLimit });

  const staff = requireAuth(ROLES.TEACHER, ROLES.DIRECTOR);
  const teacher = requireAuth(ROLES.TEACHER);

  const router = Router();
  router.get('/questions', staff, controller.listQuestions);
  router.get('/quizzes', staff, controller.listQuizzes);
  // Antes de `/quizzes/:quizId` para que "ai-drafts" no se tome como id.
  router.get('/quizzes/ai-drafts/status', teacher, controller.getAiDraftStatus);
  router.post('/quizzes/ai-drafts', teacher, aiDraftLimit, controller.createAiDraft);
  router.post('/quizzes', teacher, controller.createQuiz);
  router.get('/quizzes/:quizId', staff, controller.getQuiz);
  router.patch('/quizzes/:quizId', teacher, controller.updateQuiz);
  router.get('/quizzes/:quizId/pdf', staff, controller.exportQuizPdf);
  router.get('/groups/:groupId/assignments', staff, controller.listAssignments);
  router.post('/groups/:groupId/assignments', teacher, controller.createAssignment);
  router.get('/assignments/:assignmentId', staff, controller.getAssignment);
  return router;
}
