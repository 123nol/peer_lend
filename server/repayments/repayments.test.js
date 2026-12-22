const test = require('node:test');
const assert = require('node:assert/strict');
const {once} = require('node:events');

const {createActorVerifier} = require('./auth');
const {createRepaymentCommands} = require('./commands');
const {createRepaymentServer} = require('./index');

function memoryFirestore(seed) {
  const records = new Map(Object.entries(seed));
  let queue = Promise.resolve();
  const snapshot = (path, data) => ({
    exists: records.has(path), data: () => structuredClone(data),
  });
  return {
    records,
    collection: collection => ({
      doc: id => ({id, path: collection + '/' + id}),
      where: (field, op, value) => ({collection, field, op, value}),
    }),
    runTransaction(fn) {
      const pending = queue.then(async () => {
        const writes = [];
        const readBeforeWrite = () => assert.equal(writes.length, 0);
        const transaction = {
          async get(ref) {
            readBeforeWrite();
            if (ref.path) return snapshot(ref.path, records.get(ref.path));
            assert.equal(ref.op, '==');
            return {docs: [...records]
              .filter(([path, data]) => path.startsWith(ref.collection + '/') &&
                data[ref.field] === ref.value)
              .map(([path, data]) => snapshot(path, data))};
          },
          create(ref, data) {
            writes.push(() => {
              assert.equal(records.has(ref.path), false);
              records.set(ref.path, structuredClone(data));
            });
          },
          set(ref, data) {
            writes.push(() => records.set(ref.path, structuredClone(data)));
          },
          update(ref, data) {
            writes.push(() => {
              assert.equal(records.has(ref.path), true);
              records.set(ref.path, {...records.get(ref.path), ...structuredClone(data)});
            });
          },
        };
        const result = await fn(transaction);
        writes.forEach(write => write());
        return result;
      });
      queue = pending.catch(() => {});
      return pending;
    },
  };
}

const alice = {uid: 'alice'};
const bob = {uid: 'bob'};
const stranger = {uid: 'stranger'};
const date = '2026-12-21';
const now = () => new Date('2026-12-22T00:00:00Z');
const payment = {instalmentId: 'first', amountMinor: 600, recordedAt: date,
  operationId: 'attempt-1', note: '  handed over  '};

function setup(extra = {}) {
  const loan = {borrowerId: alice.uid, lenderId: bob.uid, participantIds: [alice.uid, bob.uid],
    instalments: [{id: 'first', amountMinor: 1000}]};
  const db = memoryFirestore({'loans/loan-1': loan, 'loans/loan-2': loan, ...extra});
  return {db, commands: createRepaymentCommands({db, now})};
}

test('participant records payment and only the other participant confirms it', async () => {
  const {db, commands} = setup();
  const {repaymentId} = await commands.recordRepayment(alice, 'loan-1', payment);
  const path = 'repayments/' + repaymentId;
  assert.deepEqual(db.records.get(path), {
    loanId: 'loan-1', instalmentId: 'first', amountMinor: 600, recordedBy: alice.uid,
    recordedAt: new Date(date), status: 'pending', note: 'handed over', hasDemoReceipt: false,
  });
  await assert.rejects(commands.confirmRepayment(alice, 'loan-1', repaymentId),
    {status: 403, code: 'other_participant_required'});
  await assert.rejects(commands.confirmRepayment(stranger, 'loan-1', repaymentId),
    {status: 403, code: 'participant_required'});
  await assert.rejects(commands.confirmRepayment(bob, 'loan-2', repaymentId),
    {status: 404, code: 'repayment_missing'});
  assert.equal(db.records.get(path).status, 'pending');
  assert.deepEqual(await commands.confirmRepayment(bob, 'loan-1', repaymentId), {repaymentId});
  assert.deepEqual(await commands.confirmRepayment(bob, 'loan-1', repaymentId), {repaymentId});
  assert.equal(db.records.get(path).status, 'confirmed');
  assert.equal(db.records.get(path).confirmedBy, bob.uid);
});

test('retry has one effect; reused operation ID with different input is rejected', async () => {
  const {db, commands} = setup();
  const results = await Promise.all([
    commands.recordRepayment(alice, 'loan-1', payment),
    commands.recordRepayment(alice, 'loan-1', payment),
  ]);
  assert.deepEqual(results[0], results[1]);
  assert.equal([...db.records.keys()].filter(path => path.startsWith('repayments/')).length, 1);
  await assert.rejects(
    commands.recordRepayment(alice, 'loan-1', {...payment, amountMinor: 601}),
    {status: 409, code: 'operation_id_reused'});
  await assert.rejects(commands.recordRepayment(alice, 'loan-2', payment),
    {status: 409, code: 'operation_id_reused'});
  // The other participant's operation ID is scoped to them, not Alice.
  const second = await commands.recordRepayment(bob, 'loan-1', {...payment, amountMinor: 400});
  assert.notEqual(results[0].repaymentId, second.repaymentId);
});

test('combined pending and confirmed allocations cannot exceed the instalment', async () => {
  const {commands} = setup({
    'repayments/seed': {loanId: 'loan-1', instalmentId: 'first', status: 'confirmed',
      amountMinor: 100},
    'repayments/other-loan': {loanId: 'loan-2', instalmentId: 'first', status: 'pending',
      amountMinor: 1000},
  });
  const results = await Promise.allSettled([
    commands.recordRepayment(alice, 'loan-1', payment),
    commands.recordRepayment(bob, 'loan-1', payment),
  ]);
  assert.equal(results.filter(x => x.status === 'fulfilled').length, 1);
  assert.equal(results.find(x => x.status === 'rejected').reason.code, 'amount_exceeds_available');
  await commands.recordRepayment(bob, 'loan-1',
    {...payment, amountMinor: 300, operationId: 'last-part'});
  await assert.rejects(commands.recordRepayment(alice, 'loan-1',
    {...payment, amountMinor: 1, operationId: 'overflow'}),
    {status: 409, code: 'amount_exceeds_available'});
});

test('rejects unrelated actors, unknown instalments, invalid amounts and dates', async () => {
  const {commands, db} = setup();
  await assert.rejects(commands.recordRepayment(stranger, 'loan-1', payment),
    {status: 403, code: 'participant_required'});
  await assert.rejects(commands.recordRepayment(alice, 'loan-1', {...payment, instalmentId: 'x'}),
    {status: 404, code: 'instalment_missing'});
  await assert.rejects(commands.recordRepayment(alice, 'loan-1', {...payment, amountMinor: 0}),
    {status: 400, code: 'invalid_amount'});
  for (const recordedAt of ['2026-02-30', '2026-12-23', '1999-12-31']) {
    await assert.rejects(commands.recordRepayment(alice, 'loan-1', {...payment, recordedAt}),
      {status: 400, code: 'invalid_recorded_at'});
  }
  assert.equal(db.records.size, 2);
});

test('token verifier requests a revocation check and distinguishes outages', async () => {
  const verify = createActorVerifier({
    async verifyIdToken(token, checkRevoked) {
      assert.equal(checkRevoked, true);
      if (token === 'expired') throw Object.assign(new Error(), {code: 'auth/id-token-expired'});
      if (token === 'outage') throw new Error('offline');
      return {uid: 'alice', name: 'Alice'};
    },
  });
  assert.deepEqual(await verify('Bearer good'), {uid: 'alice', displayName: 'Alice'});
  await assert.rejects(verify('Basic good'), {status: 401, code: 'sign_in_required'});
  await assert.rejects(verify('Bearer expired'), {status: 401, code: 'invalid_session'});
  await assert.rejects(verify('Bearer outage'), {status: 503, code: 'auth_unavailable'});
});

test('HTTP passes a verified actor instead of trusting the submitted identity', async t => {
  const {db} = setup();
  const server = createRepaymentServer({
    db, now, appOrigins: ['http://localhost:8082'],
    auth: {async verifyIdToken(token, checkRevoked) {
      assert.equal(checkRevoked, true);
      if (!['alice', 'bob'].includes(token)) {
        throw Object.assign(new Error(), {code: 'auth/invalid-id-token'});
      }
      return {uid: token};
    }},
  });
  server.listen(0, '127.0.0.1');
  t.after(() => new Promise(resolve => server.close(resolve)));
  await once(server, 'listening');
  const url = 'http://127.0.0.1:' + server.address().port + '/loans/loan-1/repayments';
  const json = (token, body) => ({
    method: 'POST', headers: {'Content-Type': 'application/json', Authorization: 'Bearer ' + token},
    body: JSON.stringify(body),
  });
  const preflight = await fetch(url, {method: 'OPTIONS', headers: {Origin: 'http://localhost:8082'}});
  assert.equal(preflight.status, 204);
  assert.match(preflight.headers.get('access-control-allow-headers'), /authorization/i);
  assert.equal((await fetch(url, {method: 'POST'})).status, 401);
  assert.equal((await fetch(url, json('invalid', payment))).status, 401);
  assert.equal((await fetch(url, json('alice', []))).status, 400);
  assert.equal((await fetch(url, json('alice', {note: 'x'.repeat(5000)}))).status, 413);
  const recorded = await fetch(url, json('alice', {...payment, recordedBy: 'bob'}));
  assert.equal(recorded.status, 200);
  const {repaymentId} = await recorded.json();
  assert.equal(db.records.get('repayments/' + repaymentId).recordedBy, 'alice');
  const confirmUrl = url + '/' + repaymentId + '/confirm';
  assert.equal((await fetch(confirmUrl, json('alice', {}))).status, 403);
  assert.equal((await fetch(confirmUrl, json('bob', {}))).status, 200);
});
