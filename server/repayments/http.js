const {RepaymentError} = require('./errors');

const repaymentPath = /^\/loans\/([^/]+)\/repayments(?:\/([^/]+)\/confirm)?$/;
const maxBodyBytes = 4096;

async function parseBody(req) {
  const chunks = [];
  let length = 0;
  for await (const chunk of req.iterator({destroyOnReturn: false})) {
    length += chunk.length;
    if (length > maxBodyBytes) throw new RepaymentError(413, 'body_too_large');
    chunks.push(chunk);
  }
  if (!length) return {};
  try {
    const body = JSON.parse(Buffer.concat(chunks).toString('utf8'));
    if (!body || typeof body !== 'object' || Array.isArray(body)) throw new SyntaxError();
    return body;
  } catch {
    throw new RepaymentError(400, 'invalid_request_body');
  }
}

function writeJson(res, status, body, headers = {}) {
  res.writeHead(status, {'Content-Type': 'application/json', ...headers});
  res.end(JSON.stringify(body));
}

function createRepaymentHandler({commands, verifyActor, appOrigins = []}) {
  const allowedOrigins = new Set(appOrigins);
  return async function handleRepayments(req, res) {
    const route = repaymentPath.exec(req.url.split('?', 1)[0]);
    if (!route) return false;

    const origin = req.headers.origin;
    res.setHeader('Vary', 'Origin');
    if (allowedOrigins.has(origin)) {
      res.setHeader('Access-Control-Allow-Origin', origin);
      if (req.method === 'OPTIONS') {
        res.writeHead(204, {
          'Access-Control-Allow-Methods': 'POST',
          'Access-Control-Allow-Headers': 'Authorization, Content-Type',
        });
        res.end();
        return true;
      }
    }

    if (req.method !== 'POST') {
      writeJson(res, 405, {error: 'method_not_allowed'}, {Allow: 'POST'});
      return true;
    }

    try {
      const actor = await verifyActor(req.headers.authorization);
      const body = await parseBody(req);
      const [, loanId, repaymentId] = route;
      const result = repaymentId
        ? await commands.confirmRepayment(actor, loanId, repaymentId)
        : await commands.recordRepayment(actor, loanId, body);
      writeJson(res, 200, result);
    } catch (error) {
      if (!res.destroyed) {
        const status = error instanceof RepaymentError ? error.status : 500;
        const code = error instanceof RepaymentError ? error.code : 'repayment_failed';
        writeJson(res, status, {error: code}, status === 413 ? {Connection: 'close'} : {});
      }
    }
    return true;
  };
}

module.exports = {createRepaymentHandler, parseBody, writeJson};
