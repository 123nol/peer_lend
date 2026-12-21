// Drafted with ChatGPT. Student review and verification required before submission.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'cached_loan_reader.dart';
import 'drift_loan_cache.dart';

/// The integration PR supplies the production Drift connection and remote
/// fetcher. The legacy in-memory demo stays enabled until both are provided.
final driftLoanCacheProvider = Provider<DriftLoanCache?>((ref) => null);
final fetchLoanSnapshotsProvider = Provider<FetchLoanSnapshots?>((ref) => null);

final loanCacheSessionsProvider = Provider<LoanCacheSessions>(
  (ref) => LoanCacheSessions(
    ref.watch(driftLoanCacheProvider),
    ref.watch(fetchLoanSnapshotsProvider),
  ),
);

final accountLoanReadProvider = FutureProvider.autoDispose
    .family<LoanRead, String>((ref, uid) {
      final reader = ref.watch(loanCacheSessionsProvider).forAccount(uid);
      if (reader == null) {
        throw StateError('Persistent loan reads are not configured.');
      }
      return reader.refresh();
    });

class LoanCacheSessions {
  LoanCacheSessions(this.cache, this.fetch);

  final DriftLoanCache? cache;
  final FetchLoanSnapshots? fetch;
  final _readers = <String, CachedLoanReader>{};

  bool get isConfigured => cache != null && fetch != null;

  CachedLoanReader? forAccount(String uid) => isConfigured
      ? _readers.putIfAbsent(uid, () => CachedLoanReader(uid, cache!, fetch!))
      : null;

  Future<void> close(String uid) async {
    final reader = _readers.remove(uid);
    if (reader != null) {
      await reader.closeSession();
    } else {
      await cache?.clearAccount(uid);
    }
  }
}
