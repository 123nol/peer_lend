const test = require('node:test');
const assert = require('node:assert/strict');
const {createExplanationProvider, handleExplanation} = require('./explanations');

const env = {
  LLM_ENDPOINT: 'https://provider.example.test/v1/chat/completions',
  LLM_MODEL: 'fixture-model',
  LLM_API_KEY: 'fixture-key',
};
const terms = {principalMinor: 100000, annualRateBps: 1200, months: 3};
const input = {...terms, consent: true};
const interest = 'Simple interest uses the original amount, the annual rate and the time borrowed.';
const rounding = 'The final payment includes the rounding remainder so the payments add up to the total.';
const prose = interest + ' ' + rounding;

function completion(content, refusal = null, finish_reason = 'stop') {
  return Response.json({choices: [{message: {content, refusal}, finish_reason}]});
}

test('the model receives only the terms and server-calculated schedule', async () => {
  const explain = createExplanationProvider(env, async (url, options) => {
    assert.equal(url.href, env.LLM_ENDPOINT);
    assert.equal(options.headers.Authorization, 'Bearer fixture-key');
    assert.equal(options.redirect, 'error');
    assert.ok(options.signal instanceof AbortSignal);
    const payload = JSON.parse(options.body);
    assert.equal(payload.model, env.LLM_MODEL);
    assert.deepEqual(payload.messages.map(m => m.role), ['system', 'user']);
    assert.deepEqual(JSON.parse(payload.messages[1].content), {
      ...terms, totalMinor: 103000, installmentsMinor: [34333, 34333, 34334],
    });
    return completion(prose);
  });
  assert.deepEqual(await handleExplanation(input, explain),
    {status: 200, body: {source: 'ai', explanation: prose}});
});

test('only complete HTTPS configuration enables the provider', () => {
  assert.equal(createExplanationProvider({}), null);
  for (const invalid of [
    {LLM_MODEL: ''}, {LLM_API_KEY: ''}, {LLM_ENDPOINT: undefined},
    {LLM_ENDPOINT: 'http://provider.example.test'},
    {LLM_ENDPOINT: 'https://example.test/?key=secret'},
    {LLM_ENDPOINT: 'https://user:password@example.test'},
  ]) {
    assert.throws(() => createExplanationProvider({...env, ...invalid}));
  }
});

test('errors, refusals, invented numbers and advice return a generic fallback signal', async () => {
  const unavailable = {status: 503, body: {error: 'explanation_unavailable'}};
  assert.deepEqual(await handleExplanation(input, null), unavailable);
  for (const provider of [
    () => { throw new DOMException('private message', 'TimeoutError'); },
    () => new Response('private provider error', {status: 429}),
    () => new Response('invalid JSON'),
    () => Response.json({choices: []}),
    () => completion(prose, 'refused'),
    () => completion(prose, null, 'length'),
    () => completion(null),
    () => completion(prose.replace('the rounding remainder', '900 ETB after rounding')),
    () => completion(prose.replace('the rounding remainder', 'eight birr after rounding')),
    () => completion(prose.replace('The final payment', 'Take this loan, the final payment')),
  ]) {
    assert.deepEqual(await handleExplanation(input, createExplanationProvider(env, provider)),
      unavailable);
  }
});

test('rounding reconciles payments with the total and cannot change interest', async () => {
  const wrong = interest + ' ' +
    'The final payment includes rounding so the total interest matches the calculated amount.';
  const provider = createExplanationProvider(env, () => completion(wrong));
  assert.equal((await handleExplanation(input, provider)).status, 503);
});

test('a reversed interest claim selects the local fallback even with a correct schedule', async () => {
  const wrong = 'Simple interest grows as the annual rate is smaller for the same principal. ' + rounding;
  const provider = createExplanationProvider(env, () => completion(wrong));
  assert.deepEqual(await handleExplanation(input, provider),
    {status: 503, body: {error: 'explanation_unavailable'}});
});

test('accepts only statements supported by the specific calculator result', async () => {
  const noInterest = 'There is no interest because the annual rate is zero.';
  const equal = 'The total divides evenly, so every monthly payment is the same.';
  const single = 'The full amount is due in a single payment.';
  const rounded = 'The interest rounds to zero for this amount, rate and term.';
  const examples = [
    [{...input, annualRateBps: 0, months: 2}, noInterest, equal],
    [{...input, annualRateBps: 1, principalMinor: 100, months: 1}, rounded, single],
    [{...input, months: 1}, interest, single],
    [{...input, months: 2}, interest, equal],
    [input, interest, rounding],
  ];

  for (const [terms, first, second] of examples) {
    const send = text => handleExplanation(terms, createExplanationProvider(env, () => completion(text)));
    const result = await send(first + '\n' + second);
    assert.deepEqual(result, {status: 200, body: {source: 'ai', explanation: first + ' ' + second}});
    const wrongPayment = second === rounding ? equal : rounding;
    assert.equal((await send(first + ' ' + wrongPayment)).status, 503);
    const wrongRate = first === noInterest ? rounded : noInterest;
    assert.equal((await send(wrongRate + ' ' + second)).status, 503);
  }
});
