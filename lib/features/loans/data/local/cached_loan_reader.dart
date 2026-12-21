// Drafted with ChatGPT. Student review and verification required before submission.
import 'drift_loan_cache.dart';
import 'loan_snapshot.dart';

typedef FetchLoanSnapshots = Future<List<LoanSnapshot>> Function(String uid);

/// The remote adapter maps only transient transport failures to this type.
/// Authorization errors and unexpected payloads must never show cached data.
class LoanSourceUnavailable implements Exception {
  const LoanSourceUnavailable();
}

class LoanRead {
  const LoanRead(this.snapshot, {required this.isStale});

  final CachedLoans snapshot;
  final bool isStale;

  LoanSnapshot? find(String loanId) =>
      snapshot.loans.where((item) => item.loan.id == loanId).firstOrNull;
}

/// One instance per authenticated session. Call closeSession on explicit
/// sign-out; it prevents an in-flight fetch from restoring the cleared rows.
class CachedLoanReader {
  CachedLoanReader(this.uid, this._cache, this._fetch);

  final String uid;
  final DriftLoanCache _cache;
  final FetchLoanSnapshots _fetch;
  bool _closed = false;
  Future<LoanRead>? _pending;

  Future<LoanRead> refresh() {
    _ensureOpen();
    return _pending ??= _refresh().whenComplete(() => _pending = null);
  }

  Future<LoanRead> _refresh() async {
    final List<LoanSnapshot> fresh;
    try {
      fresh = await _fetch(uid);
    } on LoanSourceUnavailable {
      _ensureOpen();
      final cached = await _cache.read(uid);
      _ensureOpen();
      if (cached == null) rethrow;
      return LoanRead(cached, isStale: true);
    }
    _ensureOpen();
    final timestamp = DateTime.now().toUtc();
    await _cache.replaceAccount(uid, fresh, timestamp);
    _ensureOpen();
    return LoanRead(
      CachedLoans(List.unmodifiable(fresh), timestamp),
      isStale: false,
    );
  }

  Future<void> closeSession() async {
    _closed = true;
    // If a write is already queued, clear behind it. Do not wait for network.
    await _cache.clearAccount(uid);
  }

  void _ensureOpen() {
    if (_closed) throw StateError('The loan cache session has ended.');
  }
}
