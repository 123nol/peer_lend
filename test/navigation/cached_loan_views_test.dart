import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/core/providers/lending_providers.dart';
import 'package:peer_lend/core/router/app_router.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/features/loans/data/local/cached_loan_reader.dart';
import 'package:peer_lend/features/loans/data/local/drift_loan_cache.dart';
import 'package:peer_lend/features/loans/data/local/loan_cache_providers.dart';
import 'package:peer_lend/features/loans/presentation/home_screen.dart';
import 'package:peer_lend/features/loans/presentation/loan_detail_screen.dart';
import 'package:peer_lend/features/repayments/presentation/repayment_form_screen.dart';
import 'package:peer_lend/main.dart';

import '../data/loan_cache_test.dart' show date, fixture;

void main() {
  final screens = [
    (
      path: '/home',
      widgetType: HomeScreen,
      empty: 'A fresh start',
      data: 'Peer loan',
      error: 'Loan records could not be loaded.',
    ),
    (
      path: '/loans/loan-1',
      widgetType: LoanDetailScreen,
      empty: 'Record unavailable',
      data: 'Repayment schedule',
      error: 'Loan records could not be loaded.',
    ),
    (
      path: '/loans/loan-1/repayments/new',
      widgetType: RepaymentFormScreen,
      empty: 'Record unavailable',
      data: 'Save repayment record',
      error: 'Could not load the loan',
    ),
  ];

  for (final screen in screens) {
    testWidgets('${screen.path} shows loading, empty, data and error', (
      tester,
    ) async {
      final reads = StreamController<LoanRead>.broadcast();
      addTearDown(reads.close);
      final fixtureRead = StreamProvider<LoanRead>((ref) => reads.stream);
      final container = ProviderContainer(
        overrides: [
          visibleLoanBookProvider.overrideWith((ref) => ref.watch(fixtureRead)),
        ],
      );
      addTearDown(container.dispose);
      await container
          .read(authProvider.notifier)
          .signIn('abel@demo.test', 'demo1234');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const PeerLendApp(),
        ),
      );
      container.read(routerProvider).go(screen.path);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      Finder inScreen(Finder matching) => find.descendant(
        of: find.byType(screen.widgetType),
        matching: matching,
      );
      expect(inScreen(find.byType(CircularProgressIndicator)), findsOneWidget);

      reads.add(LoanRead(CachedLoans([], date), isStale: false));
      await tester.pumpAndSettle();
      expect(inScreen(find.text(screen.empty)), findsOneWidget);

      reads.add(LoanRead(CachedLoans([fixture()], date), isStale: false));
      await tester.pumpAndSettle();
      expect(inScreen(find.text(screen.data)), findsOneWidget);

      reads.addError(StateError('fixture network failure'));
      await tester.pumpAndSettle();
      expect(inScreen(find.text(screen.error)), findsOneWidget);
    });
  }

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
