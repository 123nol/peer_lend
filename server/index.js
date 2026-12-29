const http = require('node:http');
const {calculateRepayment} = require('./repayment');
const {createExplanationProvider, handleExplanation} = require('./explanations');
const {createOfferCommands, OfferError} = require('./offers/commands');
const {createRequestCommands, LendingError} = require('./lending/requests');
const {createLendingHandler} = require('./lending/http');
const {createActorVerifier} = require('./repayments/auth');
const {createRepaymentCommands} = require('./repayments/commands');
const {RepaymentError} = require('./repayments/errors');
const {createRepaymentHandler, parseBody, writeJson} = require('./repayments/http');

function createServer({db, auth, appOrigins = [], now, explain}) {
  const verifyActor = createActorVerifier(auth);
  const offers = createOfferCommands(db);
  const lending = createLendingHandler(createRequestCommands({db, calculateRepayment, now}));
  const repayments = createRepaymentHandler({
    commands: createRepaymentCommands({db, now}), verifyActor, appOrigins,
  });
  const origins = new Set(appOrigins);

  return http.createServer(async (req, res) => {
    try {
      res.setHeader('Vary', 'Origin');
      if (req.headers.origin !== undefined && !origins.has(req.headers.origin)) {
        return writeJson(res, 403, {error: 'origin_denied'});
      }
      if (await repayments(req, res)) return;
      const pathname = req.url.split('?', 1)[0];
      if (pathname === '/health' && req.method === 'GET') {
        return writeJson(res, 200, {ok: true});
      }
      const edit = /^\/offers\/([^/]+)\/edit$/.exec(pathname);
      const preview = pathname === '/repayment-preview';
      const explanation = pathname === '/explanations';
      const publish = pathname === '/offers';
      const request = /^\/(?:offers\/[^/]+\/requests|requests\/[^/]+\/(?:decision|confirm))$/.test(pathname);
      if (!preview && !explanation && !publish && !edit && !request) {
        return writeJson(res, 404, {error: 'not_found'});
      }

      if (origins.has(req.headers.origin)) {
        res.setHeader('Access-Control-Allow-Origin', req.headers.origin);
        if (req.method === 'OPTIONS') {
          res.writeHead(204, {
            'Access-Control-Allow-Methods': 'POST',
            'Access-Control-Allow-Headers': 'Authorization, Content-Type',
          });
          return res.end();
        }
      }
      if (req.method !== 'POST') {
        return writeJson(res, 405, {error: 'method_not_allowed'}, {Allow: 'POST'});
      }
      const actor = preview ? null : await verifyActor(req.headers.authorization);
      const body = await parseBody(req);
      if (preview) return writeJson(res, 200, calculateRepayment(body));
      if (explanation) {
        const result = await handleExplanation(body, explain);
        return writeJson(res, result.status, result.body, {'Cache-Control': 'no-store'});
      }
      if (publish) return writeJson(res, 200, await offers.publish(actor, body));
      if (edit) return writeJson(res, 200, await offers.edit(actor, edit[1], body));
      const result = await lending({method: req.method, pathname, actor, body});
      return writeJson(res, result.status, result.body);
    } catch (error) {
      if (res.destroyed) return;
      if (error instanceof OfferError || error instanceof LendingError || error instanceof RepaymentError) {
        return writeJson(res, error.status, {error: error.code},
          error.status === 413 ? {Connection: 'close'} : {});
      }
      if (error instanceof RangeError) return writeJson(res, 400, {error: 'invalid_terms'});
      console.error(error);
      return writeJson(res, 500, {error: 'service_failed'});
    }
  });
}

if (require.main === module) {
  const projectId = process.env.GCLOUD_PROJECT || 'demo-peer-lend';
  if (process.env.NODE_ENV === 'production' || !projectId.startsWith('demo-') ||
      !process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error('Set the Auth and Firestore emulator hosts and use a demo project.');
  }
  const {initializeApp} = require('firebase-admin/app');
  const {getAuth} = require('firebase-admin/auth');
  const {getFirestore} = require('firebase-admin/firestore');
  const app = initializeApp({projectId});
  const port = Number(process.env.PEERLEND_PORT || 8081);
  const appOrigins = (process.env.PEERLEND_APP_ORIGINS ||
    'http://localhost:8082,http://127.0.0.1:8082').split(',').map(origin => origin.trim());
  const explain = createExplanationProvider(process.env);
  createServer({db: getFirestore(app), auth: getAuth(app), appOrigins, explain})
    .listen(port, '127.0.0.1', () => console.log('PeerLend API listening on port ' + port));
}

module.exports = {createServer};
