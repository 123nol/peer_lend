const {calculateRepayment} = require('./repayment');

// The calculator determines which statements are true for this loan. Let
// the model choose emphasis and wording, never the facts or any amounts.
function wordingFor({principalMinor, annualRateBps, totalMinor, installmentsMinor}) {
  let interest;
  if (annualRateBps === 0) {
    interest = [
      'There is no interest because the annual rate is zero.',
      'At a zero rate, the total repayment equals the amount borrowed.',
    ];
  } else if (totalMinor === principalMinor) {
    interest = [
      'The interest rounds to zero for this amount, rate and term.',
      'After rounding, the interest is too small to change the total repayment.',
    ];
  } else {
    interest = [
      'Simple interest uses the original amount, the annual rate and the time borrowed.',
      'Interest is charged on the original amount for the length of the loan.',
      'A longer term means more time for simple interest to build up on the original amount.',
    ];
  }

  let schedule;
  if (installmentsMinor.length === 1) {
    schedule = [
      'The full amount is due in a single payment.',
      'The schedule shows one payment for the full repayment amount.',
    ];
  } else if (installmentsMinor.at(-1) === installmentsMinor[0]) {
    schedule = [
      'The total divides evenly, so every monthly payment is the same.',
      'All monthly payments are equal, including the final payment.',
    ];
  } else {
    schedule = [
      'The final payment includes the rounding remainder so the payments add up to the total.',
      'The last payment is larger because the total does not divide evenly across the months.',
    ];
  }
  return {interest, schedule};
}

function instruction({interest, schedule}) {
  return [
    'Help a student understand this fictional ETB loan. Choose the clearest explanation for these terms.',
    'Copy one interest sentence and one payment sentence exactly, in that order.',
    'Separate them with a space. Return only those two sentences without quotes, labels, numbers or advice.',
    'Interest sentences', ...interest, 'Payment sentences', ...schedule,
  ].join('\n');
}

function readExplanation(choice, {interest, schedule}) {
  const message = choice?.message;
  const text = message?.content;
  if (choice?.finish_reason !== 'stop' || message?.refusal ||
      typeof text !== 'string' || text.length > 460) {
    throw new Error('No usable explanation.');
  }
  const selected = text.trim().replace(/\s+/g, ' ');
  for (const first of interest) {
    for (const second of schedule) {
      const explanation = first + ' ' + second;
      if (selected === explanation) return explanation;
    }
  }
  throw new Error('Explanation did not match the calculated terms.');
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
    const wording = wordingFor(terms);
    const response = await request(url, {
      method: 'POST',
      redirect: 'error',
      signal: AbortSignal.timeout(7000),
      headers: {Authorization: 'Bearer ' + key, 'Content-Type': 'application/json'},
      body: JSON.stringify({
        model,
        messages: [
          {role: 'system', content: instruction(wording)},
          {role: 'user', content: JSON.stringify(terms)},
        ],
        max_tokens: 140,
      }),
    });
    if (!response.ok) throw new Error('Provider unavailable.');
    return readExplanation((await response.json())?.choices?.[0], wording);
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
