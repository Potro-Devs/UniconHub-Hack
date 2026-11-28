import cors from 'cors';
import express from 'express';
import { env } from './config/env.js';
import { createAssessmentsRouter } from './modules/assessments/assessments.routes.js';
import { createAuthRouter, createSecretAttemptsLimit } from './modules/auth/auth.routes.js';
import { createCurriculumRouter } from './modules/curriculum/curriculum.routes.js';
import { createDiagnosticsRouter } from './modules/diagnostics/diagnostics.routes.js';
import { createGroupsRouter } from './modules/groups/groups.routes.js';
import { createAnalyticsRouter } from './modules/analytics/analytics.routes.js';
import { createGamesRouter } from './modules/games/games.routes.js';
import { createDemoSponsorAssetsRouter, loadDemoSponsors } from './modules/games/games.demo-sponsors.js';
import { createInterventionsRouter } from './modules/interventions/interventions.routes.js';
import { createPaperModeRouter } from './modules/paper-mode/paper-mode.routes.js';
import { createMobileDeliveryMiddleware } from './modules/mobile-sync/mobile-sync.middleware.js';
import { createTutoringRouter } from './modules/tutoring/tutoring.routes.js';
import { createMobileScansRouter } from './modules/mobile-scans/mobile-scans.routes.js';
import { installFrontend } from './shared/middleware/serveFrontend.js';
import { createRequireAuth } from './shared/middleware/authenticate.js';
import { createErrorHandler, notFoundHandler } from './shared/middleware/errorHandler.js';

/**
 * Crea la aplicación Express. Recibe la conexión y la configuración para poder probarla
 * con una base en memoria.
 *
 * @param {{ db: import('node:sqlite').DatabaseSync, config?: object, logger?: Console }} deps
 */
export function createApp({ db, config = env, logger = console, now, scanFetch, scanTimeoutMs }) {
  const app = express();
  app.disable('x-powered-by');
  app.use(cors({ origin: config.corsOrigin }));
  const requireAuth = createRequireAuth({ secret: config.jwtSecret });
  app.use('/api/v1/mobile/scans', createMobileScansRouter({ config, requireAuth, fetchImpl: scanFetch, timeoutMs: scanTimeoutMs }));
  app.use(express.json({ limit: '100kb' }));
  app.use('/api/v1', createMobileDeliveryMiddleware({ db, requireAuth }));

  /**
   * Endpoint base de verificación de salud del servicio.
   */
  app.get('/api/v1/health', (_req, res) => {
    res.status(200).json({
      data: { status: 'ok', service: 'axi-backend' },
      meta: { version: 'v1' },
    });
  });

  // Compartido: al restablecer la imagen secreta (groups) se liberan los intentos del alumno (auth).
  const secretLimit = createSecretAttemptsLimit(config);
  app.use('/api/v1/auth', createAuthRouter({ db, config, requireAuth, secretLimit }));
  app.use('/api/v1/groups', createGroupsRouter({ db, requireAuth, onSecretReset: secretLimit.resetStudent }));
  app.use('/api/v1/curriculum', createCurriculumRouter({ db, requireAuth }));
  app.use('/api/v1/assessments', createAssessmentsRouter({ db, requireAuth }));
  app.use('/api/v1/paper', createPaperModeRouter({ db, requireAuth }));
  app.use('/api/v1/diagnostics', createDiagnosticsRouter({ db, requireAuth }));
  // `now` permite fijar la fecha en pruebas (próxima sesión del CTE); por defecto, la fecha real.
  app.use('/api/v1/analytics', createAnalyticsRouter({ db, requireAuth, now }));
  // Marcas de demostración de los juegos patrocinados: solo si el servidor tiene su carpeta (no viene en git).
  const demoSponsors = loadDemoSponsors(config.demoSponsorsDir, logger);
  app.use('/api/v1/demo-sponsors', createDemoSponsorAssetsRouter(demoSponsors));
  app.use('/api/v1/games', createGamesRouter({ db, requireAuth, demoSponsors }));
  app.use('/api/v1/interventions', createInterventionsRouter({ db, requireAuth }));
  app.use('/api/v1/tutoring', createTutoringRouter({ db, requireAuth }));

  app.use('/api', notFoundHandler);
  installFrontend(app);
  app.use(createErrorHandler({ logger }));
  return app;
}
