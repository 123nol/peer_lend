const test = require('node:test');
const assert = require('node:assert/strict');
const {Readable} = require('node:stream');
const {productionConfig, checkAccess} = require('./production');
const {createServer} = require('./index');

const env = {
  GOOGLE_APPLICATION_CREDENTIALS: '/etc/secrets/firebase-admin.json',
  GCLOUD_PROJECT: 'peerlend-project',
  PORT: '10000',
};

test('production is native-only and requires a mounted secret, correct project and host port', () => {
  assert.deepEqual(productionConfig(env), {port: 10000});
  for (const invalid of [
    {FIREBASE_AUTH_EMULATOR_HOST: 'localhost:9099'}, {FIRESTORE_EMULATOR_HOST: ''},
    {GCLOUD_PROJECT: undefined}, {GCLOUD_PROJECT: 'demo-peer-lend'},
    {GOOGLE_CLOUD_PROJECT: 'different-project'}, {PEERLEND_APP_ORIGINS: '*'},
    {GOOGLE_APPLICATION_CREDENTIALS: undefined}, {GOOGLE_APPLICATION_CREDENTIALS: 'local.json'},
    {PORT: '0'}, {PORT: '65536'}, {PORT: '0x50'}, {PORT: undefined},
  ]) {
    assert.throws(() => productionConfig({...env, ...invalid}));
  }
});

test('startup probes require both Auth and Firestore access', async () => {
  const missing = {getUser: async () => { throw {code: 'auth/user-not-found'}; }};
  const denied = async () => { throw new Error('permission denied'); };
  const db = get => ({collection: () => ({doc: () => ({get})})});
  await checkAccess(missing, db(async () => ({})));
  await assert.rejects(checkAccess({getUser: denied}, db(denied)), /permission denied/);
  await assert.rejects(checkAccess(missing, db(denied)), /permission denied/);
});

// Exercise the production request listener without opening a network port.
function api(explain) {
  const server = createServer({
    auth: {async verifyIdToken(token, revoked) {
      assert.equal(token, 'fictional-session');
      assert.equal(revoked, true);
      return {uid: 'fictional', name: 'Fictional lender'};
    }},
    db: {collection: () => ({})},
    explain,
  });
  const [handle] = server.listeners('request');
  return async (url, {method = 'POST', headers = {}, body = {}} = {}) => {
    const req = Object.assign(Readable.from([Buffer.from(JSON.stringify(body))]),
      {url, method, headers});
    const res = {
      headers: {},
      setHeader(name, value) { this.headers[name] = value; },
      writeHead(status, values) { this.status = status; Object.assign(this.headers, values); },
      end(value) { this.body = value && JSON.parse(value); },
    };
    await handle(req, res);
    return res;
  };
}

const terms = {principalMinor: 100000, annualRateBps: 1200, months: 3};

test('health, preview and protected routes handle native and browser requests', async () => {
  const send = api();
  const health = await send('/health', {method: 'GET'});
  assert.equal(health.status, 200);
  assert.deepEqual(health.body, {ok: true});
  assert.deepEqual((await send('/repayment-preview', {body: terms})).body,
    {totalMinor: 103000, installmentsMinor: [34333, 34333, 34334]});
  assert.equal((await send('/repayment-preview', {body: {...terms, months: 0}})).status, 400);
  for (const route of ['/offers', '/loans/loan/repayments', '/explanations']) {
    assert.equal((await send(route)).status, 401);
    for (const method of ['POST', 'OPTIONS']) {
      const result = await send(route, {method, headers: {origin: 'https://example.test'}});
      assert.equal(result.status, 403);
      assert.equal(result.headers['Access-Control-Allow-Origin'], undefined);
    }
  }
});

test('only verified, consenting callers with valid terms reach the model', async () => {
  const calls = [];
  const send = api(async data => { calls.push(data); return 'Explanation'; });
  const headers = {authorization: 'Bearer fictional-session'};
  const body = {...terms, consent: true};
  const post = input => send('/explanations', {body: input, headers});
  assert.equal((await send('/explanations', {body})).status, 401);
  assert.equal((await post(terms)).status, 403);
  assert.equal((await post({...body, consent: 'true'})).status, 403);
  assert.equal((await post({...body, consent: false})).status, 403);
  assert.equal((await post({...body, months: 0})).status, 400);
  for (const key of ['name', 'note', 'password', 'token', 'installmentsMinor', 'totalMinor']) {
    assert.equal((await post({...body, [key]: 'private'})).status, 400);
  }
  assert.deepEqual(calls, []);
  const result = await post(body);
  assert.equal(result.status, 200);
  assert.equal(result.headers['Cache-Control'], 'no-store');
  assert.deepEqual(result.body, {source: 'ai', explanation: 'Explanation'});
  assert.deepEqual(calls, [{...terms, totalMinor: 103000, installmentsMinor: [34333, 34333, 34334]}]);
});
