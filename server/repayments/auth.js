const {RepaymentError} = require('./errors');

const invalidTokens = new Set([
  'auth/argument-error',
  'auth/id-token-expired',
  'auth/id-token-revoked',
  'auth/invalid-id-token',
  'auth/user-disabled',
  'auth/user-not-found',
]);

function createActorVerifier(auth) {
  return async function verifyActor(authorization) {
    const token = typeof authorization === 'string'
      ? /^Bearer ([^\s,]+)$/i.exec(authorization)?.[1]
      : null;
    if (!token) throw new RepaymentError(401, 'sign_in_required');

    try {
      const claims = await auth.verifyIdToken(token, true);
      if (typeof claims.uid !== 'string' || !claims.uid) {
        throw new RepaymentError(401, 'invalid_session');
      }
      return {uid: claims.uid, displayName: claims.name};
    } catch (error) {
      if (error instanceof RepaymentError) throw error;
      if (invalidTokens.has(error?.code)) {
        throw new RepaymentError(401, 'invalid_session');
      }
      throw new RepaymentError(503, 'auth_unavailable');
    }
  };
}

module.exports = {createActorVerifier};
