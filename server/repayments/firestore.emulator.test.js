const test = require('node:test');
const assert = require('node:assert/strict');
const {once} = require('node:events');
const {randomUUID} = require('node:crypto');

const {createRepaymentServer} = require('./index');

const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const firestoreHost = process.env.FIRESTORE_EMULATOR_HOST;
const projectId = process.env.GCLOUD_PROJECT || 'demo-peer-lend';
const enabled = Boolean(authHost && firestoreHost && projectId.startsWith('demo-'));

test('Firebase Auth tokens and Firestore repayment transactions through HTTP', {
  skip: enabled ? false : 'Requires Firebase Auth and Firestore emulators and a demo-* project',
  timeout: 60000,
}, async t => {
  const {initializeApp, deleteApp} = require('firebase-admin/app');
  const {getAuth} = require('firebase-admin/auth');
  const {getFirestore} = require('firebase-admin/firestore');
  const app = initializeApp({projectId});
  const db = getFirestore(app);
  const auth = getAuth(app);
  const loanId = 'loan-' + randomUUID();

  async function user() {
    const response = await fetch('http://' + authHost +
      '/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-api-key', {
      method: 'POST',
      headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({
        email: randomUUID() + '@example.test', password: 'test-password', returnSecureToken: true,
      }),
    });
    const body = await response.json();
    assert.equal(response.status, 200, JSON.stringify(body));
    return body;
  }

  const created = [];
  let server;
  t.after(async () => {
    if (server?.listening) await new Promise(resolve => server.close(resolve));
    await Promise.allSettled(created.map(account => auth.deleteUser(account.localId)));
    await deleteApp(app);
  });
  for (let i = 0; i < 3; i++) created.push(await user());
  const [borrower, lender, other] = created;
  await db.collection('loans').doc(loanId).set({
    borrowerId: borrower.localId, lenderId: lender.localId,
    participantIds: [borrower.localId, lender.localId],
    instalments: [{id: 'one', amountMinor: 1000}],
  });

  server = createRepaymentServer({db, auth, now: () => new Date('2026-12-22T00:00:00Z')});
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const baseUrl = 'http://127.0.0.1:' + server.address().port + '/loans/' + loanId + '/repayments';
  const post = (account, body, path = '') => fetch(baseUrl + path, {
    method: 'POST',
    headers: {Authorization: 'Bearer ' + account.idToken, 'Content-Type': 'application/json'},
    body: JSON.stringify(body),
  });

  const attempt = {instalmentId: 'one', amountMinor: 600, recordedAt: '2026-12-21'};
  assert.equal((await post(other, {...attempt, operationId: 'unrelated'})).status, 403);
  const actors = [borrower, lender];
  const requests = actors.map((account, index) => ({...attempt, operationId: 'record-' + index}));
  const results = await Promise.all(actors.map((account, index) => post(account, requests[index])));
  const bodies = await Promise.all(results.map(response => response.json()));
  assert.deepEqual(results.map(response => response.status).sort(), [200, 409],
    JSON.stringify(bodies));
  assert.equal(bodies.find(body => body.error).error, 'amount_exceeds_available');
  const winner = bodies.findIndex(body => body.repaymentId);
  const {repaymentId} = bodies[winner];

  const retry = await post(actors[winner], requests[winner]);
  assert.equal(retry.status, 200);
  assert.deepEqual(await retry.json(), {repaymentId});
  const confirmPath = '/' + repaymentId + '/confirm';
  assert.equal((await post(actors[winner], {}, confirmPath)).status, 403);
  assert.equal((await post(other, {}, confirmPath)).status, 403);
  assert.equal((await post(actors[1 - winner], {}, confirmPath)).status, 200);
  const payments = await db.collection('repayments').where('loanId', '==', loanId).get();
  assert.equal(payments.size, 1);
  assert.equal(payments.docs[0].get('status'), 'confirmed');
  assert.equal(payments.docs[0].get('confirmedBy'), actors[1 - winner].localId);
});
