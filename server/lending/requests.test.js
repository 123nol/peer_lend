const test = require('node:test');
const assert = require('node:assert/strict');
const {createRequestCommands} = require('./requests.js');
const {createLendingHandler} = require('./http.js');

// Serialize test transactions and publish staged writes only on success.
// Firestore's own retry and rules behavior needs a separate emulator run.
function fixtureDatabase(initial) {
  let records = new Map(Object.entries(initial));
  let tail = Promise.resolve();
  let nextId = 0;
  const ref = (collection, id) => ({id, path: `${collection}/${id}`});
  return {
    collection(collection) {
      function query(filters, maxResults) {
        return {
          collection, filters, maxResults,
          where(field, operator, value) {
            assert.equal(operator, '==');
            return query([...filters, [field, value]], maxResults);
          },
          limit(maxResults) { return query(filters, maxResults); },
        };
      }
      return {...query([]), doc: (id = `generated-${++nextId}`) => ref(collection, id)};
    },
    runTransaction(callback) {
      const result = tail.then(async () => {
        const staged = new Map(records);
        let writing = false;
        function snapshot(document) {
          const value = staged.get(document.path);
          return {id: document.id, ref: document, exists: !!value, data: () => value};
        }
        function write(document, value) {
          writing = true;
          staged.set(document.path, structuredClone(value));
        }
        const outcome = await callback({
          get: async target => {
            assert.equal(writing, false, 'complete reads before writing');
            if (target.path) return snapshot(target);
            const prefix = `${target.collection}/`;
            return {docs: [...staged].filter(([path, value]) => path.startsWith(prefix) &&
              target.filters.every(([field, expected]) => value[field] === expected))
              .slice(0, target.maxResults)
              .map(([path]) => snapshot(ref(target.collection, path.slice(prefix.length))))};
          },
          create(document, value) {
            assert.equal(staged.has(document.path), false);
            write(document, value);
          },
          set: write,
          update(document, fields) {
            assert.ok(staged.has(document.path));
            write(document, {...staged.get(document.path), ...fields});
          },
        });
        records = staged;
        return outcome;
      });
      tail = result.catch(() => {});
      return result;
    },
    read: path => records.get(path),
    count: collection => [...records.keys()].filter(path => path.startsWith(`${collection}/`)).length,
    seed: (path, value) => records.set(path, value),
  };
}

const terms = {principalMinor: 100000, annualRateBps: 1200, termMonths: 3, currency: 'ETB'};
const sara = {uid: 'lender'};
const abel = {uid: 'borrower', displayName: 'Abel'};
const secondBorrower = {uid: 'second-borrower'};
const outsider = {uid: 'outsider'};
const offer = {lenderId: sara.uid, status: 'available', version: 1, terms};

function setup() {
  const db = fixtureDatabase({'offers/offer-1': offer});
  const commands = createRequestCommands({
    db,
    now: () => new Date('2026-01-31T12:00:00Z'),
    calculateRepayment: input => {
      assert.deepEqual(input, {principalMinor: 100000, annualRateBps: 1200, months: 3});
      return {installmentsMinor: [34333, 34333, 34334]};
    },
  });
  const submit = (actor = abel, operationId = 'submit-1', expectedOfferVersion = 1) =>
    commands.submitRequest(actor, {offerId: 'offer-1', operationId, expectedOfferVersion});
  return {db, commands, submit};
}

test('confirmation commits agreed terms and returns the same loan on retry', async () => {
  const {db, commands, submit} = setup();
  const {requestId} = await submit();
  await commands.decideRequest(sara, requestId, {approve: true});
  assert.equal(db.read('offers/offer-1').reservedRequestId, requestId);
  assert.equal(db.count('loans'), 0);
  const result = await commands.confirmRequest(abel, requestId);
  assert.deepEqual(await commands.confirmRequest(abel, requestId), result);
  assert.equal(db.count('loans'), 1);
  const loan = db.read(`loans/${result.loanId}`);
  assert.deepEqual(loan.termsSnapshot, terms);
  assert.deepEqual(loan.instalments.map(({dueDate, amountMinor}) => [dueDate, amountMinor]), [
    ['2026-02-28', 34333], ['2026-03-31', 34333], ['2026-04-30', 34334],
  ]);
  assert.equal(db.read(`requests/${requestId}`).status, 'confirmed');
  assert.equal(db.read('offers/offer-1').status, 'funded');
});

test('submission retry replays the request and other attempts are rejected until decline', async () => {
  const {db, commands, submit} = setup();
  const [first, retry] = await Promise.all([submit(), submit()]);
  assert.deepEqual(first, retry);
  await assert.rejects(submit(abel, 'submit-1', 2), {code: 'operation_id_reused'});
  await assert.rejects(submit(abel, 'submit-2'), {code: 'request_already_exists'});
  await commands.decideRequest(sara, first.requestId, {approve: false});
  const second = await submit(abel, 'submit-2');
  assert.notEqual(first.requestId, second.requestId);
  assert.deepEqual(await submit(), first);
  assert.equal(db.count('requests'), 2);
});

test('request actions enforce actor roles and reject stale offer terms', async () => {
  const {db, commands, submit} = setup();
  await assert.rejects(submit(null), {code: 'sign_in_required'});
  await assert.rejects(submit(sara), {code: 'own_offer'});
  const {requestId} = await submit();
  await assert.rejects(commands.decideRequest(outsider, requestId, {approve: true}),
    {code: 'lender_required'});
  await assert.rejects(commands.confirmRequest(sara, requestId), {code: 'borrower_required'});
  db.seed('offers/offer-1', {...offer, version: 2});
  await assert.rejects(commands.decideRequest(sara, requestId, {approve: true}), {code: 'stale_terms'});
  assert.equal(db.read(`requests/${requestId}`).status, 'pending');
  assert.equal(db.read('offers/offer-1').status, 'available');
});

test('a competing approval leaves one reservation and one approved request', async () => {
  const {db, commands, submit} = setup();
  const first = await submit();
  const second = await submit(secondBorrower);
  const decisions = await Promise.allSettled([first, second].map(({requestId}) =>
    commands.decideRequest(sara, requestId, {approve: true})));
  assert.equal(decisions.filter(result => result.status === 'fulfilled').length, 1);
  const winner = db.read('offers/offer-1').reservedRequestId;
  for (const {requestId} of [first, second]) {
    assert.equal(db.read(`requests/${requestId}`).status, requestId === winner ? 'approved' : 'declined');
  }
});

test('HTTP dispatch derives the offer ID from the route and reports command errors', async () => {
  const {commands} = setup();
  const handle = createLendingHandler(commands);
  const request = {method: 'POST', pathname: '/offers/offer-1/requests',
    body: {offerId: 'other', borrowerId: 'other', expectedOfferVersion: 1, operationId: 'submit-1'}};
  assert.deepEqual(await handle(request), {status: 401, body: {error: 'sign_in_required'}});
  assert.equal(await handle({...request, pathname: '/repayment-preview'}), null);
  assert.equal((await handle({...request, method: 'GET'})).status, 405);
  assert.equal((await handle({...request, actor: abel})).status, 200);
});

test('approval leaves all records untouched when too many requests are pending', async () => {
  const {db, commands, submit} = setup();
  const {requestId} = await submit();
  const request = db.read(`requests/${requestId}`);
  for (let index = 0; index < 499; index += 1) {
    db.seed(`requests/competitor-${index}`, {...request, borrowerId: `borrower-${index}`});
  }
  await assert.rejects(commands.decideRequest(sara, requestId, {approve: true}),
    {code: 'too_many_pending_requests'});
  assert.equal(db.read('offers/offer-1').status, 'available');
  assert.equal(db.read(`requests/${requestId}`).status, 'pending');
  assert.equal(db.read('requests/competitor-0').status, 'pending');
});
