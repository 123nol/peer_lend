const test = require('node:test');
const assert = require('node:assert/strict');
const {once} = require('node:events');
const {randomUUID} = require('node:crypto');
const {initializeApp, deleteApp} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');
const {getFirestore} = require('firebase-admin/firestore');
const {createServer} = require('./index');

test('the shared API publishes through confirmed repayment with real emulator accounts',
  {timeout: 90000}, async t => {
    const projectId = process.env.GCLOUD_PROJECT || 'demo-peer-lend';
    const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
    assert.match(projectId, /^demo-/);
    assert.ok(authHost && process.env.FIRESTORE_EMULATOR_HOST,
      'Run with the Auth and Firestore emulators');
    const app = initializeApp({projectId});
    const db = getFirestore(app);
    const auth = getAuth(app);
    const server = createServer({db, auth, appOrigins: ['http://127.0.0.1:8082']});
    const users = [];
    t.after(async () => {
      if (server.listening) await new Promise(resolve => server.close(resolve));
      await Promise.allSettled(users.map(user => auth.deleteUser(user.localId)));
      await deleteApp(app);
    });
    async function register() {
      const response = await fetch(
        `http://${authHost}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-api-key`,
        {method: 'POST', headers: {'Content-Type': 'application/json'},
          body: JSON.stringify({email: `${randomUUID()}@example.test`,
            password: 'classroom-password', returnSecureToken: true})},
      );
      const account = await response.json();
      assert.equal(response.status, 200, JSON.stringify(account));
      users.push(account);
      return account;
    }
    const [lender, borrower, outsider] = await Promise.all([register(), register(), register()]);
    server.listen(0, '127.0.0.1');
    await once(server, 'listening');
    const base = `http://127.0.0.1:${server.address().port}`;
    async function post(path, input, user, expected = 200) {
      const response = await fetch(base + path, {
        method: 'POST',
        headers: {'Content-Type': 'application/json',
          ...(user ? {Authorization: `Bearer ${user.idToken}`} : {})},
        body: JSON.stringify(input),
      });
      const body = await response.json();
      assert.equal(response.status, expected, JSON.stringify(body));
      return body;
    }

    const terms = {principalMinor: 100000, annualRateBps: 1200, termMonths: 3, currency: 'ETB'};
    assert.deepEqual(await post('/repayment-preview', {...terms, months: terms.termMonths}),
      {totalMinor: 103000, installmentsMinor: [34333, 34333, 34334]});
    const publish = {terms, operationId: randomUUID()};
    await post('/offers', publish, null, 401);
    const {offerId} = await post('/offers', publish, lender);
    assert.deepEqual(await post('/offers', publish, lender), {offerId});
    const edit = {terms, expectedVersion: 1};
    await post(`/offers/${offerId}/edit`, edit, outsider, 403);
    await post(`/offers/${offerId}/edit`, edit, lender);
    await post(`/offers/${offerId}/edit`, edit, lender, 409);
    const request = {expectedOfferVersion: 2, operationId: randomUUID()};
    const {requestId} = await post(`/offers/${offerId}/requests`, request, borrower);
    await post(`/requests/${requestId}/decision`, {approve: true}, lender);
    await post(`/offers/${offerId}/edit`, {...edit, expectedVersion: 2}, lender, 409);
    const {loanId} = await post(`/requests/${requestId}/confirm`, {}, borrower);
    assert.deepEqual(await post(`/requests/${requestId}/confirm`, {}, borrower), {loanId});
    const loan = (await db.doc(`loans/${loanId}`).get()).data();
    assert.deepEqual(loan.participantIds.sort(), [lender.localId, borrower.localId].sort());
    assert.deepEqual(loan.instalments.map(item => item.amountMinor), [34333, 34333, 34334]);

    const payment = {
      instalmentId: loan.instalments[0].id, amountMinor: 1000,
      recordedAt: new Date().toISOString().slice(0, 10), operationId: randomUUID(),
    };
    await post(`/loans/${loanId}/repayments`, payment, outsider, 403);
    const {repaymentId} = await post(`/loans/${loanId}/repayments`, payment, borrower);
    await post(`/loans/${loanId}/repayments/${repaymentId}/confirm`, {}, borrower, 403);
    await post(`/loans/${loanId}/repayments/${repaymentId}/confirm`, {}, lender);
    const repayment = (await db.doc(`repayments/${repaymentId}`).get()).data();
    assert.equal(repayment.status, 'confirmed');
    assert.equal(repayment.confirmedBy, lender.localId);

    const preflight = await fetch(base + '/offers', {method: 'OPTIONS',
      headers: {Origin: 'http://127.0.0.1:8082',
        'Access-Control-Request-Method': 'POST',
        'Access-Control-Request-Headers': 'authorization,content-type'}});
    assert.equal(preflight.status, 204);
    assert.equal(preflight.headers.get('access-control-allow-origin'), 'http://127.0.0.1:8082');
  });
