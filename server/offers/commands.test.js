const {test} = require('node:test');
const assert = require('node:assert/strict');
const {createOfferCommands} = require('./commands');

const lender = {uid: 'lender', displayName: 'Sara'};
const other = {uid: 'other'};
const terms = {principalMinor: 100000, annualRateBps: 1200, termMonths: 3, currency: 'ETB'};

function fixture() {
  const records = new Map();
  let next = 0;
  const db = {
    collection: collection => ({doc: (id = String(++next)) => ({
      id, path: `${collection}/${id}`,
    })}),
    async runTransaction(run) {
      const pending = new Map();
      const result = await run({
        get: ref => ({
          exists: records.has(ref.path),
          get: field => records.get(ref.path)?.[field],
        }),
        create: (ref, data) => pending.set(ref.path, data),
        update: (ref, changes) => pending.set(ref.path, {...records.get(ref.path), ...changes}),
      });
      for (const [path, data] of pending) records.set(path, data);
      return result;
    },
  };
  return {records, commands: createOfferCommands(db)};
}

test('publishes one offer per actor and operation, with identity from the session', async () => {
  const {records, commands} = fixture();
  const input = {terms, operationId: 'publish-1', lenderId: other.uid};
  const result = await commands.publish(lender, input);
  assert.deepEqual(await commands.publish(lender, input), result);
  assert.deepEqual(records.get(`offers/${result.offerId}`), {
    lenderId: lender.uid, lenderName: 'Sara', terms, status: 'available', version: 1,
  });
  assert.equal(records.size, 2);
  await assert.rejects(commands.publish(lender, {...input, terms: {...terms, termMonths: 4}}),
    {code: 'operation_id_reused'});
  await assert.rejects(commands.publish(lender, {...input, terms: {...terms, currency: 'USD'}}),
    {code: 'invalid_currency'});
});

test('only the owner can edit an available offer at its current revision', async () => {
  const {records, commands} = fixture();
  const {offerId} = await commands.publish(lender, {terms, operationId: 'publish-1'});
  const edit = {terms: {...terms, termMonths: 4}, expectedVersion: 1};
  await assert.rejects(commands.edit(other, offerId, edit), {code: 'lender_required'});
  await commands.edit(lender, offerId, edit);
  assert.equal(records.get(`offers/${offerId}`).version, 2);
  assert.equal(records.get(`offers/${offerId}`).terms.termMonths, 4);
  await assert.rejects(commands.edit(lender, offerId, edit), {code: 'stale_terms'});
  const row = records.get(`offers/${offerId}`);
  records.set(`offers/${offerId}`, {...row, status: 'reserved'});
  await assert.rejects(commands.edit(lender, offerId, {...edit, expectedVersion: 2}),
    {code: 'offer_unavailable'});
  assert.equal(records.get(`offers/${offerId}`).version, 2);
});
