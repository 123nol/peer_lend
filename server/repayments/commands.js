const {RepaymentError} = require('./errors');

function requireId(value) {
  if (typeof value !== 'string' || !/^[A-Za-z0-9_-]{1,160}$/.test(value)) {
    throw new RepaymentError(400, 'invalid_id');
  }
}

function actorId(actor) {
  if (typeof actor?.uid !== 'string' || !actor.uid) {
    throw new RepaymentError(401, 'sign_in_required');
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

function requireParticipant(loan, uid) {
  if (!loan) throw new RepaymentError(404, 'loan_missing');
  if (uid !== loan.borrowerId && uid !== loan.lenderId) {
    throw new RepaymentError(403, 'participant_required');
  }
}

function parseRecordedAt(value, now) {
  if (typeof value !== 'string' ||
      !/^\d{4}-\d{2}-\d{2}(?:T(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2}))?$/.test(value)) {
    throw new RepaymentError(400, 'invalid_recorded_at');
  }
  const day = value.slice(0, 10);
  const dayStart = new Date(day);
  const date = new Date(value);
  if (!Number.isFinite(dayStart.getTime()) || dayStart.toISOString().slice(0, 10) !== day ||
      !Number.isFinite(date.getTime()) ||
      date < new Date('2000-01-01') || date > now) {
    throw new RepaymentError(400, 'invalid_recorded_at');
  }
  return date;
}

function timestampMillis(value) {
  return typeof value?.toMillis === 'function' ? value.toMillis() : value?.getTime?.();
}

function createRepaymentCommands({db, now = () => new Date()}) {
  const loans = db.collection('loans');
  const repayments = db.collection('repayments');
  const allocations = db.collection('repaymentAllocations');

  async function recordRepayment(actor, loanId, input = {}) {
    const uid = actorId(actor);
    if (!input || typeof input !== 'object' || Array.isArray(input)) {
      throw new RepaymentError(400, 'invalid_request_body');
    }
    const {instalmentId, amountMinor, recordedAt, operationId, note = ''} = input;
    requireId(loanId);
    requireId(instalmentId);
    requireId(operationId);
    if (!Number.isSafeInteger(amountMinor) || amountMinor <= 0) {
      throw new RepaymentError(400, 'invalid_amount');
    }
    if (typeof note !== 'string' || note.trim().length > 500) {
      throw new RepaymentError(400, 'invalid_note');
    }
    const savedNote = note.trim();
    const date = parseRecordedAt(recordedAt, now());
    const paymentRef = repayments.doc(key(uid, operationId));
    const allocationRef = allocations.doc(key(loanId, instalmentId));

    return db.runTransaction(async transaction => {
      const loan = await read(transaction, loans.doc(loanId));
      requireParticipant(loan, uid);

      const instalment = loan.instalments?.find(item => item.id === instalmentId);
      if (!instalment) throw new RepaymentError(404, 'instalment_missing');
      if (!Number.isSafeInteger(instalment.amountMinor) || instalment.amountMinor <= 0) {
        throw new RepaymentError(409, 'invalid_instalment');
      }

      const existing = await read(transaction, paymentRef);
      if (existing) {
        if (existing.recordedBy !== uid || existing.loanId !== loanId ||
            existing.instalmentId !== instalmentId || existing.amountMinor !== amountMinor ||
            timestampMillis(existing.recordedAt) !== date.getTime() || existing.note !== savedNote) {
          throw new RepaymentError(409, 'operation_id_reused');
        }
        return {repaymentId: paymentRef.id};
      }

      // Both recorders share this document, so simultaneous writes cannot
      // allocate the same remaining amount to two different repayments.
      const allocation = await read(transaction, allocationRef);
      let allocated = allocation?.allocatedMinor ?? 0;
      if (!allocation) {
        const snapshot = await transaction.get(repayments.where('loanId', '==', loanId));
        for (const doc of snapshot.docs) {
          const payment = doc.data();
          if (payment.instalmentId !== instalmentId ||
              !['pending', 'confirmed'].includes(payment.status)) continue;
          if (!Number.isSafeInteger(payment.amountMinor) || payment.amountMinor <= 0) {
            throw new RepaymentError(409, 'invalid_allocation');
          }
          allocated += payment.amountMinor;
        }
      }
      if (!Number.isSafeInteger(allocated) || allocated < 0) {
        throw new RepaymentError(409, 'invalid_allocation');
      }
      if (amountMinor > instalment.amountMinor - allocated) {
        throw new RepaymentError(409, 'amount_exceeds_available');
      }

      transaction.set(allocationRef, {allocatedMinor: allocated + amountMinor});
      transaction.create(paymentRef, {
        loanId, instalmentId, amountMinor, recordedAt: date, recordedBy: uid,
        status: 'pending', note: savedNote, hasDemoReceipt: false,
      });
      return {repaymentId: paymentRef.id};
    });
  }

  async function confirmRepayment(actor, loanId, repaymentId) {
    const uid = actorId(actor);
    requireId(loanId);
    // The Firestore ID encodes actor and operation ID from the original write.
    if (typeof repaymentId !== 'string' || !/^[A-Za-z0-9_-]{1,1024}$/.test(repaymentId)) {
      throw new RepaymentError(400, 'invalid_id');
    }
    const paymentRef = repayments.doc(repaymentId);
    const confirmedAt = now();
    return db.runTransaction(async transaction => {
      const loan = await read(transaction, loans.doc(loanId));
      requireParticipant(loan, uid);
      const existing = await read(transaction, paymentRef);
      if (!existing || existing.loanId !== loanId) {
        throw new RepaymentError(404, 'repayment_missing');
      }
      if (existing.recordedBy === uid ||
          ![loan.borrowerId, loan.lenderId].includes(existing.recordedBy)) {
        throw new RepaymentError(403, 'other_participant_required');
      }
      if (!loan.instalments?.some(item => item.id === existing.instalmentId)) {
        throw new RepaymentError(409, 'instalment_missing');
      }
      if (existing.status === 'confirmed' && existing.confirmedBy === uid) {
        return {repaymentId};
      }
      if (existing.status !== 'pending') throw new RepaymentError(409, 'repayment_not_pending');
      transaction.update(paymentRef, {status: 'confirmed', confirmedAt, confirmedBy: uid});
      return {repaymentId};
    });
  }

  return {recordRepayment, confirmRepayment};
}

module.exports = {createRepaymentCommands};
