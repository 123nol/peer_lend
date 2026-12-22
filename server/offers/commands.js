const {calculateRepayment} = require('../repayment');

class OfferError extends Error {
  constructor(status, code) {
    super(code);
    this.status = status;
    this.code = code;
  }
}

const validId = /^[A-Za-z0-9_-]{1,128}$/;

function parseTerms(value) {
  const {principalMinor, annualRateBps, termMonths, currency} = value || {};
  try {
    calculateRepayment({principalMinor, annualRateBps, months: termMonths});
  } catch (error) {
    if (error instanceof RangeError) throw new OfferError(400, 'invalid_terms');
    throw error;
  }
  if (currency !== 'ETB') throw new OfferError(400, 'invalid_currency');
  return {principalMinor, annualRateBps, termMonths, currency};
}

function createOfferCommands(db) {
  const offers = db.collection('offers');
  const receipts = db.collection('offerReceipts');

  async function publish(actor, {terms: input, operationId}) {
    if (typeof operationId !== 'string' || !validId.test(operationId)) {
      throw new OfferError(400, 'invalid_operation_id');
    }
    const terms = parseTerms(input);
    const offer = offers.doc();
    const receiptKey = Buffer.from(JSON.stringify([actor.uid, operationId])).toString('base64url');
    const receipt = receipts.doc(receiptKey);
    return db.runTransaction(async tx => {
      const prior = await tx.get(receipt);
      if (prior.exists) {
        if (Object.keys(terms).some(field => terms[field] !== prior.get('terms')[field])) {
          throw new OfferError(409, 'operation_id_reused');
        }
        return {offerId: prior.get('offerId')};
      }
      tx.create(offer, {
        lenderId: actor.uid,
        lenderName: typeof actor.displayName === 'string' && actor.displayName.trim()
          ? actor.displayName.trim() : 'Lender',
        terms, status: 'available', version: 1,
      });
      tx.create(receipt, {offerId: offer.id, terms});
      return {offerId: offer.id};
    });
  }

  async function edit(actor, offerId, {terms: input, expectedVersion}) {
    if (!validId.test(offerId) || !Number.isSafeInteger(expectedVersion) || expectedVersion < 1) {
      throw new OfferError(400, 'invalid_offer_version');
    }
    const terms = parseTerms(input);
    const offer = offers.doc(offerId);
    return db.runTransaction(async tx => {
      const current = await tx.get(offer);
      if (!current.exists) throw new OfferError(404, 'offer_missing');
      if (current.get('lenderId') !== actor.uid) throw new OfferError(403, 'lender_required');
      if (current.get('status') !== 'available') throw new OfferError(409, 'offer_unavailable');
      if (current.get('version') !== expectedVersion) throw new OfferError(409, 'stale_terms');
      tx.update(offer, {terms, version: expectedVersion + 1});
      return {offerId};
    });
  }

  return {publish, edit};
}

module.exports = {createOfferCommands, OfferError};
