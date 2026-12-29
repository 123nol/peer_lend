// Run manually from the repository root. Public checks never load credentials.
const {randomUUID} = require('node:crypto');
const {readFileSync} = require('node:fs');
const {isDeepStrictEqual} = require('node:util');

const api = 'https://peerlend-api.onrender.com';
const project = 'peerlend-project';
const identity = 'https://identitytoolkit.googleapis.com/v1/';
const sample = {principalMinor: 100000, annualRateBps: 1200, months: 3};

async function check(label, url, {body, token, status = 200, expected} = {}) {
  const start = Date.now();
  const response = await fetch(url, {
    method: body ? 'POST' : 'GET',
    redirect: 'error',
    signal: AbortSignal.timeout(90000),
    headers: {
      ...(body && {'Content-Type': 'application/json'}),
      ...(token && {Authorization: 'Bearer ' + token}),
    },
    body: body && JSON.stringify(body),
  }).catch(() => { throw new Error(label + ' could not reach the service.'); });
  console.log(label, response.status, Date.now() - start, 'ms');
  if (response.status !== status) throw new Error(label + ' expected HTTP ' + status);
  const data = await response.json().catch(() => { throw new Error(label + ' expected JSON.'); });
  if (expected && !isDeepStrictEqual(data, expected)) throw new Error(label + ' unexpected result.');
  return data;
}

async function publicChecks() {
  await check('Health', api + '/health', {expected: {ok: true}});
  const preview = await check('Preview', api + '/repayment-preview', {
    body: sample, expected: {totalMinor: 103000, installmentsMinor: [34333, 34333, 34334]},
  });
  console.log('Verified total', preview.totalMinor / 100, 'ETB');
  await check('Invalid term', api + '/repayment-preview', {
    body: {...sample, months: 0}, status: 400, expected: {error: 'invalid_terms'},
  });
  await check('Unauthenticated write', api + '/offers', {
    body: {}, status: 401, expected: {error: 'sign_in_required'},
  });
}

async function authenticatedChecks(key) {
  if (!key) throw new Error('Provide the Firebase Web API key on standard input.');
  const query = '?key=' + encodeURIComponent(key);
  const config = await check('Firebase project', identity + 'projects' + query);
  const number = process.env.FIREBASE_PROJECT_NUMBER;
  const matchesNumber = /^\d+$/.test(number) && config.projectId === number &&
    config.authorizedDomains?.includes(project + '.firebaseapp.com');
  if (config.projectId !== project && !matchesNumber) {
    throw new Error('Cannot verify peerlend-project. Check the project number and Web API key. No signup attempted.');
  }

  const run = randomUUID();
  console.log('Test account prefix', 'peer-' + run);
  async function register(role) {
    const user = await check('Fictional ' + role, identity + 'accounts:signUp' + query, {
      body: {email: `peer-${run}-${role}@example.test`, password: randomUUID() + 'Aa1!', returnSecureToken: true},
    });
    if (!user.idToken || !user.localId) throw new Error('Missing test session.');
    return user;
  }

  const lender = await register('lender');
  await check('Consent off', api + '/explanations', {
    body: {...sample, consent: false}, token: lender.idToken, status: 403, expected: {error: 'consent_required'},
  });
  const borrower = await register('borrower');
  const outsider = await register('outsider');
  const terms = {principalMinor: sample.principalMinor, annualRateBps: sample.annualRateBps,
    termMonths: sample.months, currency: 'ETB'};
  const {offerId} = await check('Publish', api + '/offers', {
    body: {terms, operationId: randomUUID()}, token: lender.idToken,
  });
  const doc = await check('Firestore offer',
    `https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents/offers/${encodeURIComponent(offerId)}`,
    {token: lender.idToken});
  if (doc.fields?.lenderId?.stringValue !== lender.localId ||
      Number(doc.fields?.terms?.mapValue?.fields?.principalMinor?.integerValue) !== sample.principalMinor) {
    throw new Error('Could not confirm the fictional offer in Firestore.');
  }
  const {requestId} = await check('Request', api + '/offers/' + offerId + '/requests', {
    body: {expectedOfferVersion: 1, operationId: randomUUID()}, token: borrower.idToken,
  });
  await check('Approval', api + '/requests/' + requestId + '/decision', {
    body: {approve: true}, token: lender.idToken,
  });
  const {loanId} = await check('Confirmation', api + '/requests/' + requestId + '/confirm', {
    body: {}, token: borrower.idToken,
  });
  await check('Unrelated account', api + '/loans/' + loanId + '/repayments', {
    token: outsider.idToken, status: 403, expected: {error: 'participant_required'},
    body: {instalmentId: 'missing_probe', operationId: randomUUID(), amountMinor: 1, recordedAt: '2025-01-01'},
  });
  const result = await check('Hosted explanation', api + '/explanations', {
    token: borrower.idToken, body: {...sample, consent: true},
  });
  if (result.source !== 'ai' || typeof result.explanation !== 'string' ||
      !/^[A-Za-z ,.]{1,460}$/.test(result.explanation)) {
    throw new Error('Missing or unexpected AI explanation.');
  }
  console.log(result.explanation);
}

async function main() {
  const args = process.argv.slice(2);
  const fixtures = isDeepStrictEqual(args, ['--create-fixtures', '--consent']);
  if (args.length && !fixtures) throw new Error('See AI_FEATURE.md for the opt-in command.');
  await publicChecks();
  if (fixtures) {
    if (process.stdin.isTTY) throw new Error('Use the hidden key prompt in AI_FEATURE.md.');
    await authenticatedChecks(readFileSync(0, 'utf8').trim());
  }
}

main().catch(error => {
  // Never dump request URLs, provider responses, user records or tokens.
  console.error(error.message);
  process.exitCode = 1;
});
