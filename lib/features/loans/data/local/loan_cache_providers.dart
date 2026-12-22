import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'cached_loan_reader.dart';
import 'drift_loan_cache.dart';

final driftLoanCacheProvider = Provider<DriftLoanCache?>((ref) => null);
final fetchLoanSnapshotsProvider = Provider<FetchLoanSnapshots?>((ref) => null);
final loanRefreshIntervalProvider = Provider<Duration?>((ref) => null);

final loanCacheSessionsProvider = Provider<LoanCacheSessions>(
  (ref) => LoanCacheSessions(
    ref.watch(driftLoanCacheProvider),
    ref.watch(fetchLoanSnapshotsProvider),
  ),
);

final accountLoanReadProvider = FutureProvider.autoDispose
    .family<LoanRead, String>((ref, uid) async {
      final reader = ref.watch(loanCacheSessionsProvider).forAccount(uid);
      final interval = ref.watch(loanRefreshIntervalProvider);
      if (reader == null) {
        throw StateError('Persistent loan reads are not configured.');
      }
      Timer? refresh;
      ref.onDispose(() => refresh?.cancel());
      try {
        return await reader.refresh();
      } finally {
        if (interval != null && ref.mounted) {
          refresh = Timer(interval, ref.invalidateSelf);
        }
      }
    });

class LoanCacheSessions {
  LoanCacheSessions(this.cache, this.fetch);

  final DriftLoanCache? cache;
  final FetchLoanSnapshots? fetch;
  final _readers = <String, CachedLoanReader>{};
  final _closing = <String>{};

  bool get isConfigured => cache != null && fetch != null;

  CachedLoanReader? forAccount(String uid) =>
      isConfigured && !_closing.contains(uid)
      ? _readers.putIfAbsent(uid, () => CachedLoanReader(uid, cache!, fetch!))
      : null;

  void open(String uid) => _closing.remove(uid);

  Future<void> close(String uid) async {
    _closing.add(uid);
    final reader = _readers.remove(uid);
    if (reader != null) {
      await reader.closeSession();
    } else {
      await cache?.clearAccount(uid);
    }
  }
}
