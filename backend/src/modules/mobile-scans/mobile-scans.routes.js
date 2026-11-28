import express, { Router } from 'express';
import { createMobileScansRepository } from './mobile-scans.repository.js';
import { createMobileScansService } from './mobile-scans.service.js';
import { createMobileScansController } from './mobile-scans.controller.js';

export function createMobileScansRouter({ config, requireAuth, fetchImpl, timeoutMs }) {
  const router = Router();
  const repository = createMobileScansRepository({ ai: config.ai, fetchImpl, timeoutMs });
  const controller = createMobileScansController(createMobileScansService({ repository }));
  // Autenticar antes de parsear imágenes; el resto de la API conserva su límite de 100 KB.
  router.post('/read', requireAuth('teacher'), express.json({ limit: '8mb' }), controller.read);
  return router;
}
