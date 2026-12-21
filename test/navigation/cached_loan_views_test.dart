// Drafted with ChatGPT. Student review and verification required before submission.
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/core/router/app_router.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/features/loans/data/local/cached_loan_reader.dart';
import 'package:peer_lend/features/loans/data/local/drift_loan_cache.dart';
import 'package:peer_lend/features/loans/data/local/loan_cache_providers.dart';
import 'package:peer_lend/main.dart';

import '../data/loan_cache_test.dart' show date, fixture;

void main() {
  testWidgets('stale Home and Loan Detail show data without loan actions', (
    tester,
  ) async {
    final db = DriftLoanCache(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        driftLoanCacheProvider.overrideWithValue(db),
        fetchLoanSnapshotsProvider.overrideWithValue((_) async => []),
        accountLoanReadProvider('borrower').overrideWith(
          (ref) async =>
              LoanRead(CachedLoans([fixture()], date), isStale: true),
        ),
      ],
    );
    addTearDown(container.dispose);

    container.read(authProvider.notifier).signIn('abel@demo.test', 'demo1234');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PeerLendApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Showing a saved copy'), findsOneWidget);

    container.read(routerProvider).go('/loans/loan-1');
    await tester.pumpAndSettle();
    expect(find.textContaining('Showing a saved copy'), findsOneWidget);
    expect(find.text('Record repayment'), findsNothing);
    expect(find.text('Repayment schedule'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
