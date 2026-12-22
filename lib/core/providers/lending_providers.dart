import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../../features/loans/data/local/cached_loan_reader.dart';
import '../../features/loans/data/local/drift_loan_cache.dart';
import '../../features/loans/data/local/loan_cache_providers.dart';
import '../../features/loans/data/local/loan_snapshot.dart';
import '../../features/loans/presentation/loan_controller.dart';
import '../../features/offers/data/http_offer_commands.dart';
import '../../features/offers/domain/offer.dart';
import '../../features/offers/presentation/offer_controller.dart';
import '../../features/repayments/presentation/repayment_controller.dart';
import '../../features/requests/domain/loan_request.dart';
import '../../features/requests/presentation/request_controller.dart';
import '../data/authenticated_api.dart';
import '../data/firestore_lending_reads.dart';

final remoteLendingReadsProvider = Provider<LendingReads?>((ref) => null);
final peerLendApiUriProvider = Provider<Uri>(
  (ref) => Uri.parse(
    const String.fromEnvironment(
      'PEERLEND_API_URL',
      defaultValue: 'http://127.0.0.1:8081',
    ),
  ),
);

final authenticatedApiProvider = Provider<AuthenticatedApi?>((ref) => null);

final _remoteOffersProvider = StreamProvider.autoDispose
    .family<List<Offer>, String>(
      (ref, uid) => ref.watch(remoteLendingReadsProvider)!.watchOffers(uid),
    );

final _remoteRequestsProvider = StreamProvider.autoDispose
    .family<List<LoanRequest>, String>(
      (ref, uid) => ref.watch(remoteLendingReadsProvider)!.watchRequests(uid),
    );

final visibleOffersProvider = Provider<AsyncValue<List<Offer>>>((ref) {
  final user = ref.watch(authProvider);
  if (ref.watch(remoteLendingReadsProvider) == null) {
    return AsyncData(ref.watch(offersProvider));
  }
  return user == null
      ? const AsyncData([])
      : ref.watch(_remoteOffersProvider(user.id));
});

final _remoteOfferProvider = StreamProvider.autoDispose
    .family<Offer?, (String, String)>((ref, key) {
      return ref.watch(remoteLendingReadsProvider)!.watchOffer(key.$2);
    });

final visibleOfferProvider = Provider.autoDispose
    .family<AsyncValue<Offer?>, String>((ref, id) {
      final user = ref.watch(authProvider);
      if (ref.watch(remoteLendingReadsProvider) == null) {
        return AsyncData(
          ref.watch(offersProvider).where((o) => o.id == id).firstOrNull,
        );
      }
      return user == null
          ? const AsyncData(null)
          : ref.watch(_remoteOfferProvider((user.id, id)));
    });

final retryOfferProvider = Provider<void Function(String)>(
  (ref) => (id) {
    final uid = ref.read(authProvider)?.id;
    if (uid != null) ref.invalidate(_remoteOfferProvider((uid, id)));
  },
);

final visibleRequestsProvider = Provider<AsyncValue<List<LoanRequest>>>((ref) {
  final user = ref.watch(authProvider);
  if (ref.watch(remoteLendingReadsProvider) == null) {
    return AsyncData(ref.watch(myRequestsProvider));
  }
  return user == null
      ? const AsyncData([])
      : ref.watch(_remoteRequestsProvider(user.id));
});

final visibleLoanBookProvider = Provider<AsyncValue<LoanRead>>((ref) {
  final user = ref.watch(authProvider);
  if (user != null && ref.watch(loanCacheSessionsProvider).isConfigured) {
    return ref.watch(accountLoanReadProvider(user.id));
  }
  final repayments = ref.watch(repaymentsProvider);
  return AsyncData(
    LoanRead(
      CachedLoans([
        for (final loan in ref.watch(myLoansProvider))
          LoanSnapshot(
            loan,
            repayments.where((item) => item.loanId == loan.id),
          ),
      ], DateTime.now().toUtc()),
      isStale: false,
    ),
  );
});

final retryOffersProvider = Provider<void Function()>(
  (ref) => () {
    final uid = ref.read(authProvider)?.id;
    if (uid != null) ref.invalidate(_remoteOffersProvider(uid));
  },
);

final retryRequestsProvider = Provider<void Function()>(
  (ref) => () {
    final uid = ref.read(authProvider)?.id;
    if (uid != null) ref.invalidate(_remoteRequestsProvider(uid));
  },
);

String newOperationId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

abstract class LendingCommands {
  Future<String> publish(
    LoanTerms terms, {
    required String operationId,
    Offer? existing,
  });
  Future<void> request(Offer offer, String operationId);
  Future<void> decide(String id, {required bool approve});
  Future<String> confirm(String id);
}

final lendingCommandsProvider = Provider<LendingCommands>((ref) {
  final api = ref.watch(authenticatedApiProvider);
  return api == null ? _DemoLendingCommands(ref) : _HttpLendingCommands(api);
});

class _DemoLendingCommands implements LendingCommands {
  _DemoLendingCommands(this._ref);
  final Ref _ref;

  @override
  Future<String> publish(
    LoanTerms terms, {
    required String operationId,
    Offer? existing,
  }) async =>
      _ref.read(offersProvider.notifier).publish(terms, id: existing?.id);

  @override
  Future<void> request(Offer offer, String operationId) async =>
      _ref.read(requestsProvider.notifier).send(offer.id);

  @override
  Future<void> decide(String id, {required bool approve}) async =>
      _ref.read(requestsProvider.notifier).decide(id, approve: approve);

  @override
  Future<String> confirm(String id) async =>
      _ref.read(requestsProvider.notifier).confirm(id);
}

class _HttpLendingCommands implements LendingCommands {
  _HttpLendingCommands(this._api) : _offers = HttpOfferCommands(_api);
  final AuthenticatedApi _api;
  final HttpOfferCommands _offers;

  @override
  Future<String> publish(
    LoanTerms terms, {
    required String operationId,
    Offer? existing,
  }) => _offers.save(terms, operationId: operationId, existing: existing);

  @override
  Future<void> request(Offer offer, String operationId) async {
    await _api.resultId(
      ['offers', offer.id, 'requests'],
      {'operationId': operationId, 'expectedOfferVersion': offer.version},
      'requestId',
    );
  }

  @override
  Future<void> decide(String id, {required bool approve}) async {
    await _api.post(['requests', id, 'decision'], {'approve': approve});
  }

  @override
  Future<String> confirm(String id) =>
      _api.resultId(['requests', id, 'confirm'], {}, 'loanId');
}

final pendingLendingActionsProvider =
    NotifierProvider<PendingLendingActions, Set<String>>(
      PendingLendingActions.new,
    );

class PendingLendingActions extends Notifier<Set<String>> {
  Object _session = Object();
  @override
  Set<String> build() {
    ref.watch(authProvider.select((user) => user?.id));
    _session = Object();
    return {};
  }

  Future<T?> run<T>(String key, Future<T> Function() action) async {
    if (state.contains(key)) return null;
    final session = _session;
    state = {...state, key};
    try {
      final result = await action();
      return ref.mounted && identical(session, _session) ? result : null;
    } finally {
      if (ref.mounted && identical(session, _session)) {
        state = state.difference({key});
      }
    }
  }
}

final refreshLoansProvider = Provider<void Function()>(
  (ref) => () {
    final uid = ref.read(authProvider)?.id;
    if (uid != null && ref.read(loanCacheSessionsProvider).isConfigured) {
      ref.invalidate(accountLoanReadProvider(uid));
    }
  },
);
