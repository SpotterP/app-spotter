// Arranca el backend de verdad en el puerto 1338, con los datos del seed.
const { execFileSync } = require('node:child_process');
const { createRequire } = require('node:module');
const path = require('node:path');

const backend = path.resolve(process.env.BACKEND_DIR ?? '../backend-spotter');
const requireBackend = createRequire(path.join(backend, 'package.json'));
const { MongoMemoryServer } = requireBackend('mongodb-memory-server');
const mongoose = requireBackend('mongoose');

async function main() {
  const mongo = await MongoMemoryServer.create();

  Object.assign(process.env, {
    NODE_ENV: 'test',
    SERVER_PORT: '1338',
    MONGO_URL: `${mongo.getUri()}spotter_e2e`,
    AUTH_RATE_LIMIT_MAX: '1000',
    JWT_SECRET: 'hola',
    JWT_REFRESH_SECRET: 'hola',
    S3_ENDPOINT: 'http://127.0.0.1:1',
    S3_PUBLIC_URL: 'http://127.0.0.1:1',
    S3_KEY: 'e2e-key',
    S3_SECRET: 'e2e-secret',
  });

  process.chdir(backend);
  // Primero el seed
  execFileSync('node', ['--import', 'tsx', 'src/seed.ts'], { stdio: 'inherit' });

  // El test espera que hoy toque Pierna, sea el día que sea
  const today = new Date().toLocaleDateString('en-US', { weekday: 'long' }).toUpperCase();
  const db = await mongoose.createConnection(process.env.MONGO_URL).asPromise();
  await db.collection('workouts').updateMany({}, { $set: { days: [] } });
  await db.collection('workouts').updateOne({ name: 'Pierna' }, { $set: { days: [today] } });
  await db.close();

  requireBackend('tsx/cjs');
  requireBackend('./src/server.ts');
}

main().catch((error) => {
  console.error('No se pudo arrancar el backend para el e2e:', error);
  process.exit(1);
});
