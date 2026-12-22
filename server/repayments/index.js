const http = require('node:http');
const {createActorVerifier} = require('./auth');
const {createRepaymentCommands} = require('./commands');
const {createRepaymentHandler} = require('./http');

function createRepaymentServer({db, auth, appOrigins, now}) {
  const handle = createRepaymentHandler({
    commands: createRepaymentCommands({db, now}),
    verifyActor: createActorVerifier(auth),
    appOrigins,
  });
  return http.createServer(async (req, res) => {
    if (await handle(req, res)) return;
    res.writeHead(404, {'Content-Type': 'application/json'});
    res.end(JSON.stringify({error: 'not_found'}));
  });
}

if (require.main === module) {
  const projectId = process.env.GCLOUD_PROJECT || 'demo-peer-lend';
  if (!projectId.startsWith('demo-') || !process.env.FIRESTORE_EMULATOR_HOST ||
      !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error('Set the Auth and Firestore emulator hosts and use a demo project.');
  }
  const {initializeApp} = require('firebase-admin/app');
  const {getAuth} = require('firebase-admin/auth');
  const {getFirestore} = require('firebase-admin/firestore');
  const app = initializeApp({projectId});
  const port = Number(process.env.REPAYMENT_PORT || 8083);
  const appOrigins = (process.env.REPAYMENT_APP_ORIGINS ||
    'http://localhost:8082,http://127.0.0.1:8082').split(',').map(origin => origin.trim());
  createRepaymentServer({db: getFirestore(app), auth: getAuth(app), appOrigins})
    .listen(port, '127.0.0.1', () => console.log('Repayment API listening on port ' + port));
}

module.exports = {createRepaymentServer};
