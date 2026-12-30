// Generated with ChatGPT; team review pending.
import '../../domain/private_receipt.dart';

/// In-memory fallback for non-Android platforms and deterministic tests.
class MemoryReceiptStore implements ReceiptStore {
  final _records = <ReceiptKey, PrivateReceipt>{};

  @override
  Future<PrivateReceipt?> read(ReceiptKey key) async => _records[key];

  @override
  Future<void> write(ReceiptKey key, PrivateReceipt receipt) async {
    _records[key] = receipt;
  }

  @override
  Future<void> delete(ReceiptKey key) async {
    _records.remove(key);
  }

  @override
  Future<void> clearAccount(String uid) async {
    _records.removeWhere((key, _) => key.uid == uid);
  }
}

/// Serialize storage work and revoke a session immediately on account changes.
/// A late network or camera result cannot restore records after sign-out.
class ReceiptVault {
  ReceiptVault(this._store);

  final ReceiptStore _store;
  String? _uid;
  int _generation = 0;
  Future<void> _pending = Future<void>.value();

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final next = _pending.then((_) => action());
    _pending = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  Future<void> activate(String? uid) {
    final old = _uid;
    if (old == uid) return Future<void>.value();
    _uid = uid;
    _generation++;
    return old == null
        ? Future<void>.value()
        : _enqueue(() => _store.clearAccount(old));
  }

  Future<void> close(String uid) {
    if (_uid == uid) {
      _uid = null;
      _generation++;
    }
    // Queue behind any write already started. Later submissions are rejected.
    return _enqueue(() => _store.clearAccount(uid));
  }

  ReceiptSession? sessionFor(String uid) =>
      _uid == uid ? ReceiptSession._(this, uid, _generation) : null;
}

class ReceiptSession {
  ReceiptSession._(this._vault, this.uid, this._generation);

  final ReceiptVault _vault;
  final String uid;
  final int _generation;

  bool get active => _vault._uid == uid && _vault._generation == _generation;

  ReceiptKey _key(String loanId, String repaymentId) =>
      (uid: uid, loanId: loanId, repaymentId: repaymentId);

  Future<PrivateReceipt?> read(String loanId, String repaymentId) =>
      _vault._enqueue(() async {
        if (!active) return null;
        final record = await _vault._store.read(_key(loanId, repaymentId));
        return active ? record : null;
      });

  Future<bool> save(
    String loanId,
    String repaymentId,
    PrivateReceipt receipt,
  ) => _vault._enqueue(() async {
    if (!active) return false;
    await _vault._store.write(_key(loanId, repaymentId), receipt);
    return active;
  });

  Future<bool> delete(String loanId, String repaymentId) =>
      _vault._enqueue(() async {
        if (!active) return false;
        await _vault._store.delete(_key(loanId, repaymentId));
        return active;
      });
}
