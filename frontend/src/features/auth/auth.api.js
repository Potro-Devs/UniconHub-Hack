/**
 * Llamadas a `/api/v1/auth` (ver docs/api-contract.md).
 */
import { apiClient } from '@/shared/api/client';

const noAuth = { auth: false };

export const authApi = {
  login: (email, password) => apiClient.post('/auth/login', { email, password }, noAuth),
  quickLoginStatus: () => apiClient.get('/auth/quick-login', noAuth),
  /** Marcas de demostración para la franja del login: `[{ name, logoUrl }]`. */
  demoSponsors: () => apiClient.get('/demo-sponsors', noAuth),
  quickLoginTeacher: () => apiClient.post('/auth/quick-login/teacher', undefined, noAuth),
  quickLoginDirector: () => apiClient.post('/auth/quick-login/director', undefined, noAuth),
  quickLoginStudent: () => apiClient.post('/auth/quick-login/student', undefined, noAuth),
  joinGroup: (joinCode) => apiClient.post('/auth/student-join', { joinCode }, noAuth),
  /** Toca su tarjeta → qué sigue con su imagen secreta: `{ step: verify | setup | ask_teacher, imageCount, images }`. */
  selectStudent: (joinCode, studentId) =>
    apiClient.post('/auth/student-join/select', { joinCode, studentId }, noAuth),
  /** Toca su imagen secreta (o la configura la primera vez) → sesión de alumno. */
  confirmSecret: (joinCode, studentId, images) =>
    apiClient.post('/auth/student-join/secret', { joinCode, studentId, images }, noAuth),
};
