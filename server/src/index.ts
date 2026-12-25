import { config } from './config.js';
import { createApp } from './server.js';

const app = createApp();
app.server.listen(config.port, () => console.log(`[hostil] en ligne sur le port ${config.port}`));

let stopping = false;
for (const signal of ['SIGINT', 'SIGTERM'] as const) {
  process.on(signal, () => {
    if (stopping) return;
    stopping = true;
    console.log('[hostil] fermeture');
    void app.stop().then(() => process.exit(0));
    setTimeout(() => process.exit(0), 5000).unref();
  });
}
process.on('unhandledRejection', (e) => console.error('[hostil] erreur non gérée', e));
