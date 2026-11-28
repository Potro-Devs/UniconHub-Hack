import { createApp } from './app.js';
import { closeDatabase, getDatabase } from './config/database.js';
import { env } from './config/env.js';
import { runMigrations } from './db/migrate.js';
import { createClaudeClient } from './shared/ai/claude.client.js';
import { createGeminiClient } from './shared/ai/gemini.client.js';

/**
 * Punto de entrada del servidor HTTP de Axi.
 * Abre SQLite y aplica las migraciones pendientes antes de aceptar peticiones.
 */
const db = getDatabase();
const applied = runMigrations(db);
if (applied.length) {
  console.log(`Migraciones aplicadas: ${applied.join(', ')}`);
}

if (env.auth.quickLoginEnabled) {
  console.log('Acceso rápido de demostración activo (ENABLE_QUICK_LOGIN).');
}

// Sin llave (GEMINI_API_KEY o ANTHROPIC_API_KEY) el cliente es null y los borradores con IA quedan deshabilitados.
const aiClient = env.ai.provider === 'claude' ? createClaudeClient(env.ai) : createGeminiClient(env.ai);
console.log(
  aiClient
    ? `Borradores de cuestionario con IA: activos (${env.ai.provider}).`
    : 'Borradores de cuestionario con IA: deshabilitados (falta GEMINI_API_KEY).',
);

const server = createApp({ db, aiClient }).listen(env.port, () => {
  console.log(`Axi API listening on http://localhost:${env.port}`);
});

const shutdown = () => {
  server.close(() => {
    closeDatabase();
    process.exit(0);
  });
};
process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
