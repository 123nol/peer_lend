const {applicationDefault, initializeApp} = require('firebase-admin/app');
const {startLocalApi} = require('./index');

const projectId = 'peerlend-project';

if (process.env.FIRESTORE_EMULATOR_HOST || process.env.FIREBASE_AUTH_EMULATOR_HOST) {
  throw new Error('Unset both Firebase emulator host variables before starting the cloud demo.');
}

if ([process.env.GCLOUD_PROJECT, process.env.GOOGLE_CLOUD_PROJECT]
  .some(configuredProject => configuredProject && configuredProject !== projectId)) {
  throw new Error('The PeerLend cloud demo uses peerlend-project.');
}

async function main() {
  const credential = applicationDefault();
  await credential.getAccessToken();
  startLocalApi(initializeApp({projectId, credential}));
}

main().catch(() => {
  console.error('Could not start the cloud API. Check the local Google Application Default Credentials for peerlend-project.');
  process.exitCode = 1;
});
