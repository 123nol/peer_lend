const {LendingError} = require('./requests.js');

// The shared server supplies the verified actor and parsed JSON body.
function createLendingHandler(commands) {
  return async function handleLending({method, pathname, actor, body}) {
    const submit = /^\/offers\/([^/]+)\/requests$/.exec(pathname);
    const action = /^\/requests\/([^/]+)\/(decision|confirm)$/.exec(pathname);
    if (!submit && !action) return null;
    if (method !== 'POST') return {status: 405, body: {error: 'method_not_allowed'}};
    if ((submit || action[2] === 'decision') &&
        (!body || typeof body !== 'object' || Array.isArray(body))) {
      return {status: 400, body: {error: 'invalid_request_body'}};
    }

    try {
      if (submit) {
        const result = await commands.submitRequest(actor, {...body, offerId: submit[1]});
        return {status: 200, body: result};
      }
      const result = action[2] === 'decision'
        ? await commands.decideRequest(actor, action[1], body)
        : await commands.confirmRequest(actor, action[1]);
      return {status: 200, body: result};
    } catch (error) {
      if (!(error instanceof LendingError)) throw error;
      return {status: error.status, body: {error: error.code}};
    }
  };
}

module.exports = {createLendingHandler};
