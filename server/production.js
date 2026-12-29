const {randomUUID} = require('node:crypto');
const {createServer} = require('./index');
const {createExplanationProvider} = require('./explanations');

const projectId = 'peerlend-project';

function productionConfig(env) {
  if (env.FIRESTORE_EMULATOR_HOST !== undefined ||
      env.FIREBASE_AUTH_EMULATOR_HOST !== undefined) {
    throw new Error('Remove Firebase emulator settings before production startup.');
  }
  const projects = [env.GCLOUD_PROJECT, env.GOOGLE_CLOUD_PROJECT];
  if (!projects.includes(projectId) ||
      projects.some(id => id !== undefined && id !== projectId)) {
    throw new Error('Set the Firebase project to peerlend-project.');
  }
  if (!/^[1-9]\d{0,4}$/.test(env.PORT) || Number(env.PORT) > 65535) {
    throw new Error('The host must provide a valid PORT.');
  }
  if (env.PEERLEND_APP_ORIGINS) throw new Error('Browser access is disabled in production.');
  if (!/^\/etc\/secrets\/[\w.-]+\.json$/.test(env.GOOGLE_APPLICATION_CREDENTIALS)) {
    throw new Error('Configure the mounted Firebase secret file on Render.');
  }
  return {port: Number(env.PORT)};
}

// A token alone does not prove access to this project's Auth and Firestore.
// Probe random, nonexistent records without listing users or writing data.
async function checkAccess(auth, db) {
  try {
    await auth.getUser(randomUUID());
  } catch (error) {
    if (error.code !== 'auth/user-not-found') throw error;
  }
  await db.collection('offers').doc().get();
}

async function main() {
  const {port} = productionConfig(process.env);
  const explain = createExplanationProvider(process.env);
  const {applicationDefault, initializeApp} = require('firebase-admin/app');
  const {getAuth} = require('firebase-admin/auth');
  const {getFirestore} = require('firebase-admin/firestore');
  const credential = applicationDefault();
  await credential.getAccessToken();
  const app = initializeApp({projectId, credential});
  const auth = getAuth(app);
  const db = getFirestore(app);
  await checkAccess(auth, db);
  createServer({db, auth, explain})
    .listen(port, '0.0.0.0', () => console.log('PeerLend API ready'));
}

if (require.main === module) {
  main().catch(() => {
    console.error('Startup failed. Check host configuration and Firebase access for peerlend-project.');
    process.exit(1);
  });
}

module.exports = {productionConfig, checkAccess};
