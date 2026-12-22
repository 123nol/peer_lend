const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {randomUUID} = require('node:crypto');
const {initializeApp, deleteApp} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');
const {getAuth} = require('firebase-admin/auth');
const {createRequestCommands} = require('./requests.js');

test('Firestore lending rules and transactions', async t => {
  const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
  assert.ok(authHost && process.env.FIRESTORE_EMULATOR_HOST, 'Use both emulators for this suite');
  const projectId = process.env.GCLOUD_PROJECT || 'demo-peer-lend';
  assert.match(projectId, /^demo-/);
  const rules = fs.readFileSync(path.resolve(__dirname, '../../firestore.rules'), 'utf8');
  const endpoint = new URL('http://' + process.env.FIRESTORE_EMULATOR_HOST);
  const result = await fetch(new URL(`/emulator/v1/projects/${projectId}:securityRules`, endpoint), {
    method: 'PUT', headers: {'Content-Type': 'application/json'},
    body: JSON.stringify({rules: {files: [{content: rules}]}}),
  });
  assert.equal(result.status, 200, await result.text());
  const app = initializeApp({projectId});
  const auth = getAuth(app);
  const users = [];
  t.after(async () => {
    await Promise.allSettled(users.map(user => auth.deleteUser(user.uid)));
    await deleteApp(app);
  });

  async function actor() {
    const response = await fetch(
      `http://${authHost}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-api-key`,
      {method: 'POST', headers: {'Content-Type': 'application/json'},
        body: JSON.stringify({email: `${randomUUID()}@example.test`,
          password: 'classroom-password', returnSecureToken: true})},
    );
    assert.equal(response.status, 200);
    const account = await response.json();
    const user = {uid: account.localId, token: account.idToken};
    users.push(user);
    return user;
  }

  const documents = `/v1/projects/${projectId}/databases/(default)/documents`;
  async function clientRead(account, path, {method = 'GET', body, status = 200} = {}) {
    const headers = account ? {Authorization: `Bearer ${account.token}`} : {};
    if (body) headers['Content-Type'] = 'application/json';
    const response = await fetch(new URL(documents + path, endpoint), {
      method, headers, body: body ? JSON.stringify(body) : undefined,
    });
    const result = await response.json();
    assert.equal(response.status, status, JSON.stringify(result));
    if (status === 403) assert.equal(result.error.status, 'PERMISSION_DENIED');
    return result;
  }

  const filter = (fieldPath, op, stringValue) => ({
    fieldFilter: {field: {fieldPath}, op, value: {stringValue}},
  });
  async function query(account, collectionId, where, status = 200) {
    const result = await clientRead(account, ':runQuery', {
      method: 'POST', status, body: {structuredQuery: {
        from: [{collectionId}], ...(where ? {where} : {}),
      }},
    });
    return status === 200
      ? result.flatMap(item => item.document ? [item.document.name.split('/').at(-1)] : [])
      : [];
  }

  const [lender, borrowerA, borrowerB, unrelated] = await Promise.all(
    Array.from({length: 4}, actor),
  );
  const borrowers = [borrowerA, borrowerB];
  const suffix = randomUUID();
  const admin = getFirestore(app);
  const offerId = `offer-1-${suffix}`;
  const availableId = `offer-2-${suffix}`;
  const paymentId = `payment-${suffix}`;
  await admin.doc(`offers/${offerId}`).set({
    lenderId: lender.uid, version: 1, status: 'available',
    terms: {principalMinor: 100000, annualRateBps: 1200, termMonths: 3, currency: 'ETB'},
  });
  await admin.doc(`offers/${availableId}`).set({
    lenderId: lender.uid, lenderName: 'Rules fixture', version: 1, status: 'available',
    terms: {principalMinor: 100000, annualRateBps: 1200, termMonths: 3, currency: 'ETB'},
  });
  const commands = createRequestCommands({
    db: admin, calculateRepayment: () => ({installmentsMinor: [34333, 34333, 34334]}),
  });
  const submitted = await Promise.all(borrowers.map(actor => commands.submitRequest(actor, {
    offerId, expectedOfferVersion: 1, operationId: 'send-1',
  })));
  const decisions = await Promise.allSettled(submitted.map(({requestId}) =>
    commands.decideRequest(lender, requestId, {approve: true})));
  assert.equal(decisions.filter(result => result.status === 'fulfilled').length, 1);
  const rejected = decisions.find(result => result.status === 'rejected');
  assert.ok(['request_not_pending', 'offer_unavailable'].includes(rejected.reason.code));
  const winner = decisions.findIndex(result => result.status === 'fulfilled');
  const {requestId} = submitted[winner];
  const loser = submitted[1 - winner].requestId;
  assert.equal((await admin.doc(`requests/${loser}`).get()).get('status'), 'declined');
  const confirmations = await Promise.all([
    commands.confirmRequest(borrowers[winner], requestId),
    commands.confirmRequest(borrowers[winner], requestId),
  ]);
  assert.deepEqual(confirmations, [{loanId: requestId}, {loanId: requestId}]);
  assert.equal((await admin.collection('loans').where('requestId', '==', requestId).get()).size, 1);
  await admin.doc(`repayments/${paymentId}`).set({loanId: requestId, amountMinor: 100});

  const participant = borrowers[winner];
  await clientRead(participant, `/loans/${requestId}`);
  await clientRead(lender, `/loans/${requestId}`);
  const owner = filter('lenderId', 'EQUAL', lender.uid);
  const available = filter('status', 'EQUAL', 'available');
  assert.equal((await query(lender, 'offers', owner)).length, 2);
  const feed = await query(lender, 'offers', {
    compositeFilter: {op: 'OR', filters: [owner, available]},
  });
  assert.ok(feed.includes(offerId));
  const publicOffers = await query(unrelated, 'offers', available);
  assert.ok(publicOffers.includes(availableId));
  assert.ok(!publicOffers.includes(offerId));
  assert.deepEqual(await query(participant, 'requests',
    filter('participantIds', 'ARRAY_CONTAINS', participant.uid)), [requestId]);
  assert.deepEqual(await query(participant, 'repayments', filter('loanId', 'EQUAL', requestId)),
    [paymentId]);
  await query(participant, 'loans', null, 403);
  await clientRead(unrelated, `/offers/${offerId}`, {status: 403});
  await clientRead(unrelated, `/requests/${requestId}`, {status: 403});
  await clientRead(unrelated, `/repayments/${paymentId}`, {status: 403});
  await clientRead(null, `/loans/${requestId}`, {status: 403});
  await query(participant, 'requestReceipts', null, 403);
  await clientRead(participant, `/loans/${requestId}?updateMask.fieldPaths=status`, {
    method: 'PATCH', body: {fields: {status: {stringValue: 'changed'}}}, status: 403,
  });
});
