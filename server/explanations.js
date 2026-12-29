const {calculateRepayment} = require('./repayment');

const instruction = 'Explain this fictional ETB loan in two short, plain English sentences. Explain that simple interest is based on the original amount, annual rate and loan duration. Then describe how rounding affects the final monthly payment if it differs. The calculator shows all figures separately. Do not calculate, mention any numbers or quantities, suggest actions, or offer advice. Output only the two sentences.';

// Keep figures in the calculator panels. Accept only short explanations using
// loan vocabulary. Anything outside it triggers the local explanation.
const vocabulary = new Set(`
  a an the and as at by for from in of on over to with across during if which it its this
  that any each all is are was were be being has have can may simple interest original
  initial borrowed amount loan principal sum annual yearly rate percentage term duration
  length time period months based calculated computed charged determined applied applies
  depends uses using how long lasts runs money lent years year total repayment repaid
  monthly payment payments instalment instalments installment installments split divided
  evenly equal same into shares rounding rounded round rounds remainder difference
  differences small slightly higher larger more extra minor units cents cent birr final last
  includes included covers accounts absorbs added adds adjusted adjusts adjustment ensure
  ensures match matches add up exact exactly due because so correct remaining balance
  schedule scheduled division reflect reflects goes toward make sure receive receives placed
  resulting smaller vary varies part whole distributed include account amounts totals
  accounted taken out made spread between keeps consistent month fixed multiplying
  multiplied when divide divisible does not fit figure agreed
`.trim().split(/\s+/));

function readExplanation(choice) {
  const message = choice?.message;
  const text = message?.content;
  if (choice?.finish_reason !== 'stop' || message?.refusal ||
      typeof text !== 'string' || text.length > 460 ||
      !/^[a-z ,]+\. [a-z ,]+\.$/i.test(text) ||
      !/\bsimple interest\b/i.test(text) || !/\b(amount|principal)\b/i.test(text) ||
      !text.toLowerCase().match(/[a-z]+/g).every(word => vocabulary.has(word))) {
    throw new Error('No usable explanation.');
  }
  return text;
}

function createExplanationProvider(env, request = fetch) {
  const {LLM_ENDPOINT: endpoint, LLM_MODEL: model, LLM_API_KEY: key} = env;
  if (!endpoint && !model && !key) return null;
  const url = URL.parse(endpoint);
  if (!url || url.protocol !== 'https:' || url.username || url.password ||
      url.search || url.hash || !model?.trim() || !key?.trim()) {
    throw new Error('Configure an HTTPS chat completions endpoint, model and provider key.');
  }

  return async terms => {
    const response = await request(url, {
      method: 'POST',
      redirect: 'error',
      signal: AbortSignal.timeout(7000),
      headers: {Authorization: 'Bearer ' + key, 'Content-Type': 'application/json'},
      body: JSON.stringify({
        model,
        messages: [
          {role: 'system', content: instruction},
          {role: 'user', content: JSON.stringify(terms)},
        ],
        max_tokens: 140,
      }),
    });
    if (!response.ok) throw new Error('Provider unavailable.');
    return readExplanation((await response.json())?.choices?.[0]);
  };
}

async function handleExplanation(body, explain) {
  if (body.consent !== true) return {status: 403, body: {error: 'consent_required'}};
  if (Object.keys(body).some(key =>
    !['principalMinor', 'annualRateBps', 'months', 'consent'].includes(key))) {
    return {status: 400, body: {error: 'invalid_fields'}};
  }

  const {principalMinor, annualRateBps, months} = body;
  const schedule = calculateRepayment({principalMinor, annualRateBps, months});
  if (!explain) return {status: 503, body: {error: 'explanation_unavailable'}};
  try {
    const explanation = await explain({principalMinor, annualRateBps, months, ...schedule});
    return {status: 200, body: {source: 'ai', explanation}};
  } catch {
    // Do not expose provider bodies, prompts, keys or transport errors.
    return {status: 503, body: {error: 'explanation_unavailable'}};
  }
}

module.exports = {createExplanationProvider, handleExplanation};
