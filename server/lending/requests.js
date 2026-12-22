class LendingError extends Error {
  constructor(status, code) {
    super(code);
    this.status = status;
    this.code = code;
  }
}

// One additional write reserves the offer in the approval transaction.
const maxPendingRequestsPerApproval = 499;

function requireId(value) {
  if (typeof value !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(value)) {
    throw new LendingError(400, 'invalid_id');
  }
}

function requireActor(actor) {
  if (typeof actor?.uid !== 'string' || !actor.uid) {
    throw new LendingError(401, 'sign_in_required');
  }
  return actor.uid;
}

function key(...parts) {
  return Buffer.from(JSON.stringify(parts)).toString('base64url');
}

async function read(transaction, ref) {
  const snapshot = await transaction.get(ref);
  return snapshot.exists ? snapshot.data() : null;
}

function requireRecord(record) {
  if (record === null) throw new LendingError(404, 'record_missing');
  return record;
}

function sameTerms(left, right) {
  return left.principalMinor === right.principalMinor &&
    left.annualRateBps === right.annualRateBps &&
    left.termMonths === right.termMonths && left.currency === right.currency;
}

function scheduleFor(startDate, amounts, loanId) {
  const dateParts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Africa/Nairobi', year: 'numeric', month: 'numeric', day: 'numeric',
  }).formatToParts(startDate);
  const parts = Object.fromEntries(dateParts.map(({type, value}) => [type, Number(value)]));
  return amounts.map((amountMinor, index) => {
    const targetMonth = parts.month + index;
    const lastDay = new Date(Date.UTC(parts.year, targetMonth + 1, 0)).getUTCDate();
    const dueDate = new Date(Date.UTC(parts.year, targetMonth, Math.min(parts.day, lastDay)));
    return {id: `${loanId}-${index}`, dueDate: dueDate.toISOString().slice(0, 10), amountMinor};
  });
}

// The API entry point supplies the verified actor and the shared preview calculator.
function createRequestCommands({db, calculateRepayment, now = () => new Date()}) {
  const offers = db.collection('offers');
  const requests = db.collection('requests');
  const loans = db.collection('loans');
  const guards = db.collection('requestGuards');
  const receipts = db.collection('requestReceipts');

  async function submitRequest(actor, {offerId, expectedOfferVersion, operationId}) {
    const borrowerId = requireActor(actor);
    requireId(offerId);
    requireId(operationId);
    if (!Number.isSafeInteger(expectedOfferVersion) || expectedOfferVersion < 1) {
      throw new LendingError(400, 'invalid_offer_version');
    }
    const requestRef = requests.doc();
    const receiptRef = receipts.doc(key(borrowerId, operationId));
    const guardRef = guards.doc(key(offerId, borrowerId));
    const createdAt = now();
    return db.runTransaction(async transaction => {
      const receipt = await read(transaction, receiptRef);
      if (receipt) {
        if (receipt.offerId !== offerId || receipt.expectedOfferVersion !== expectedOfferVersion) {
          throw new LendingError(409, 'operation_id_reused');
        }
        return {requestId: receipt.requestId};
      }

      const offer = requireRecord(await read(transaction, offers.doc(offerId)));
      if (offer.lenderId === borrowerId) throw new LendingError(403, 'own_offer');
      if (offer.status !== 'available') throw new LendingError(409, 'offer_unavailable');
      if (offer.version !== expectedOfferVersion) throw new LendingError(409, 'stale_terms');

      const guard = await read(transaction, guardRef);
      if (guard) {
        const previous = await read(transaction, requests.doc(guard.requestId));
        if (previous && previous.status !== 'declined') {
          throw new LendingError(409, 'request_already_exists');
        }
      }

      transaction.create(requestRef, {
        offerId, borrowerId, lenderId: offer.lenderId,
        participantIds: [borrowerId, offer.lenderId],
        borrowerName: actor.displayName || 'Borrower',
        offerVersion: offer.version, termsSnapshot: offer.terms,
        status: 'pending', createdAt,
      });
      transaction.set(guardRef, {requestId: requestRef.id});
      transaction.create(receiptRef, {offerId, expectedOfferVersion, requestId: requestRef.id});
      return {requestId: requestRef.id};
    });
  }

  async function decideRequest(actor, requestId, {approve}) {
    const lenderId = requireActor(actor);
    requireId(requestId);
    if (typeof approve !== 'boolean') throw new LendingError(400, 'invalid_decision');
    const requestRef = requests.doc(requestId);
    return db.runTransaction(async transaction => {
      const request = requireRecord(await read(transaction, requestRef));
      if (request.lenderId !== lenderId) throw new LendingError(403, 'lender_required');
      if (request.status !== 'pending') throw new LendingError(409, 'request_not_pending');
      if (!approve) {
        transaction.update(requestRef, {status: 'declined'});
        return {status: 'declined'};
      }

      const offerRef = offers.doc(request.offerId);
      const offer = requireRecord(await read(transaction, offerRef));
      if (offer.lenderId !== lenderId) throw new LendingError(403, 'lender_required');
      if (offer.status !== 'available') throw new LendingError(409, 'offer_unavailable');
      if (offer.version !== request.offerVersion || !sameTerms(offer.terms, request.termsSnapshot)) {
        throw new LendingError(409, 'stale_terms');
      }

      const pending = await transaction.get(requests
        .where('offerId', '==', request.offerId)
        .where('status', '==', 'pending')
        .limit(maxPendingRequestsPerApproval + 1));
      if (pending.docs.length > maxPendingRequestsPerApproval) {
        throw new LendingError(409, 'too_many_pending_requests');
      }
      transaction.update(offerRef, {status: 'reserved', reservedRequestId: requestId});
      transaction.update(requestRef, {status: 'approved'});
      for (const candidate of pending.docs) {
        if (candidate.id !== requestId) transaction.update(candidate.ref, {status: 'declined'});
      }
      return {status: 'approved'};
    });
  }

  async function confirmRequest(actor, requestId) {
    const borrowerId = requireActor(actor);
    requireId(requestId);
    const requestRef = requests.doc(requestId);
    const loanRef = loans.doc(requestId);
    const startDate = now();
    return db.runTransaction(async transaction => {
      const request = requireRecord(await read(transaction, requestRef));
      if (request.borrowerId !== borrowerId) throw new LendingError(403, 'borrower_required');

      const existing = await read(transaction, loanRef);
      if (request.status === 'confirmed' && existing?.borrowerId === borrowerId &&
          existing.requestId === requestId) return {loanId: loanRef.id};
      if (request.status !== 'approved' || existing) {
        throw new LendingError(409, 'request_not_approved');
      }

      const offerRef = offers.doc(request.offerId);
      const offer = requireRecord(await read(transaction, offerRef));
      if (offer.lenderId !== request.lenderId || offer.status !== 'reserved' ||
          offer.reservedRequestId !== requestId || offer.version !== request.offerVersion ||
          !sameTerms(offer.terms, request.termsSnapshot)) {
        throw new LendingError(409, 'reservation_changed');
      }

      const terms = request.termsSnapshot;
      const preview = calculateRepayment({
        principalMinor: terms.principalMinor,
        annualRateBps: terms.annualRateBps,
        months: terms.termMonths,
      });
      transaction.create(loanRef, {
        requestId, borrowerId, lenderId: request.lenderId,
        participantIds: [borrowerId, request.lenderId], termsSnapshot: terms,
        startDate, instalments: scheduleFor(startDate, preview.installmentsMinor, loanRef.id),
      });
      transaction.update(offerRef, {status: 'funded'});
      transaction.update(requestRef, {status: 'confirmed'});
      return {loanId: loanRef.id};
    });
  }

  return {submitRequest, decideRequest, confirmRequest};
}

module.exports = {createRequestCommands, LendingError};
