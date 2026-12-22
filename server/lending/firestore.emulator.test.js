const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {initializeTestEnvironment, assertSucceeds, assertFails} = require('@firebase/rules-unit-testing');
const {collection, doc, getDoc, getDocs, query, setDoc, where} = require('firebase/firestore');
const {initializeApp, deleteApp} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');
const {createRequestCommands} = require('./requests.js');

test('Firestore lending rules and transactions', async t => {
  assert.ok(process.env.FIRESTORE_EMULATOR_HOST, 'Use a Firestore emulator for this suite');
  const projectId = process.env.GCLOUD_PROJECT || 'demo-peer-lend';
  assert.match(projectId, /^demo-/);
  const rules = fs.readFileSync(path.resolve(__dirname, '../../firestore.rules'), 'utf8');
  const env = await initializeTestEnvironment({projectId, firestore: {rules}});
  const app = initializeApp({projectId});
  t.after(async () => {
    await env.cleanup();
    await deleteApp(app);
  });
  await env.clearFirestore();
  const admin = getFirestore(app);
  const lender = {uid: 'lender'};
  const borrowers = [{uid: 'borrower-a'}, {uid: 'borrower-b'}];
  await admin.doc('offers/offer-1').set({
    lenderId: lender.uid, version: 1, status: 'available',
    terms: {principalMinor: 100000, annualRateBps: 1200, termMonths: 3, currency: 'ETB'},
  });
  await admin.doc('offers/offer-2').set({lenderId: lender.uid, status: 'available'});
  const commands = createRequestCommands({
    db: admin, calculateRepayment: () => ({installmentsMinor: [34333, 34333, 34334]}),
  });
  const submitted = await Promise.all(borrowers.map(actor => commands.submitRequest(actor, {
    offerId: 'offer-1', expectedOfferVersion: 1, operationId: 'send-1',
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
  assert.equal((await admin.collection('loans').get()).size, 1);
  await admin.doc('repayments/payment-1').set({loanId: requestId, amountMinor: 100});

  const participant = env.authenticatedContext(borrowers[winner].uid).firestore();
  const lenderClient = env.authenticatedContext(lender.uid).firestore();
  const unrelated = env.authenticatedContext('unrelated').firestore();
  const signedOut = env.unauthenticatedContext().firestore();
  await assertSucceeds(getDoc(doc(participant, 'loans', requestId)));
  await assertSucceeds(getDoc(doc(lenderClient, 'loans', requestId)));
  const ownOffers = await assertSucceeds(getDocs(query(collection(lenderClient, 'offers'),
    where('lenderId', '==', lender.uid))));
  assert.equal(ownOffers.size, 2);
  const availableOffers = await assertSucceeds(getDocs(query(collection(unrelated, 'offers'),
    where('status', '==', 'available'))));
  assert.deepEqual(availableOffers.docs.map(offer => offer.id), ['offer-2']);
  await assertSucceeds(getDocs(query(collection(participant, 'requests'),
    where('participantIds', 'array-contains', borrowers[winner].uid))));
  await assertSucceeds(getDocs(query(collection(participant, 'repayments'),
    where('loanId', '==', requestId))));
  await assertFails(getDocs(collection(participant, 'loans')));
  await assertFails(getDoc(doc(unrelated, 'offers', 'offer-1')));
  await assertFails(getDoc(doc(unrelated, 'requests', requestId)));
  await assertFails(getDoc(doc(unrelated, 'repayments', 'payment-1')));
  await assertFails(getDoc(doc(signedOut, 'loans', requestId)));
  await assertFails(getDocs(collection(participant, 'requestReceipts')));
  await assertFails(setDoc(doc(participant, 'loans', requestId), {status: 'changed'}, {merge: true}));
});
