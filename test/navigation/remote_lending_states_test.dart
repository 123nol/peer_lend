import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/core/data/firestore_lending_reads.dart';
import 'package:peer_lend/core/providers/lending_providers.dart';
import 'package:peer_lend/core/router/app_router.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/features/loans/data/local/cached_loan_reader.dart';
import 'package:peer_lend/features/loans/data/local/drift_loan_cache.dart';
import 'package:peer_lend/features/loans/presentation/home_screen.dart';
import 'package:peer_lend/features/offers/domain/offer.dart';
import 'package:peer_lend/features/offers/presentation/offer_form_screen.dart';
import 'package:peer_lend/features/explanations/presentation/explanation_screen.dart';
import 'package:peer_lend/features/requests/presentation/requests_screen.dart';
import 'package:peer_lend/features/requests/domain/loan_request.dart';
import 'package:peer_lend/main.dart';

import '../data/loan_cache_test.dart' show date, fixture;

const _offer = Offer(
  id: 'fixture-offer',
  lenderId: 'lender',
  lenderName: 'Sara',
  terms: LoanTerms(principalMinor: 100000, annualRateBps: 1200, termMonths: 3),
);

void main() {
  testWidgets('remote offer list shows loading, empty, data and error', (
    tester,
  ) async {
    final reads = await _open(tester, '/offers');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    reads.offers.add([]);
    await tester.pumpAndSettle();
    expect(find.text('No matching offers'), findsOneWidget);

    reads.offers.add([_offer]);
    await tester.pumpAndSettle();
    expect(find.text('From Sara'), findsOneWidget);
    expect(find.text('View offer'), findsOneWidget);

    reads.offers.addError(StateError('fixture network failure'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load offers'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('remote offer detail shows loading, data, missing and error', (
    tester,
  ) async {
    final reads = await _open(tester, '/offers/fixture-offer');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    reads.offer.add(_offer);
    await tester.pumpAndSettle();
    expect(find.text('A closer look.'), findsOneWidget);
    expect(find.text('Send request'), findsOneWidget);

    reads.offer.add(null);
    await tester.pumpAndSettle();
    expect(find.text('Record unavailable'), findsOneWidget);

    reads.offer.addError(StateError('fixture network failure'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load the offer'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('remote requests show loading, empty, data and error', (
    tester,
  ) async {
    final reads = await _open(tester, '/requests');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    reads.requests.add([]);
    await tester.pumpAndSettle();
    expect(find.text('No requests yet'), findsOneWidget);

    reads.requests.add([
      LoanRequest(
        id: 'fixture-request',
        offerId: _offer.id,
        lenderId: _offer.lenderId,
        borrowerId: 'borrower',
        borrowerName: 'Abel',
        termsSnapshot: _offer.terms,
        createdAt: DateTime.utc(2026, 12, 20),
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Your request'), findsOneWidget);
    expect(find.text('Waiting for the other participant.'), findsOneWidget);

    reads.requests.addError(StateError('fixture network failure'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load requests'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
  for (final screen in [
    (
      path: '/offers/fixture-offer/edit',
      widgetType: OfferFormScreen,
      dataLabel: 'Save changes',
      offer: _offer.copyWith(lenderId: 'borrower'),
    ),
    (
      path: '/offers/fixture-offer/explanation',
      widgetType: ExplanationScreen,
      dataLabel: 'Calculated schedule',
      offer: _offer,
    ),
  ]) {
    testWidgets('${screen.path} shows loading, data, missing and error', (
      tester,
    ) async {
      final reads = await _open(tester, screen.path);
      Finder inScreen(Finder matching) => find.descendant(
        of: find.byType(screen.widgetType),
        matching: matching,
      );
      expect(inScreen(find.byType(CircularProgressIndicator)), findsOneWidget);
      reads.offer.add(screen.offer);
      await tester.pumpAndSettle();
      expect(inScreen(find.text(screen.dataLabel)), findsOneWidget);
      reads.offer.add(null);
      await tester.pumpAndSettle();
      expect(inScreen(find.text('Record unavailable')), findsOneWidget);
      reads.offer.addError(StateError('fixture network failure'));
      await tester.pumpAndSettle();
      expect(inScreen(find.text('Could not load the offer')), findsOneWidget);
    });
  }

  testWidgets('Home distinguishes unavailable requests from an empty list', (
    tester,
  ) async {
    final reads = await _open(tester, '/home', fakeLoanBook: true);
    Finder inScreen(Finder matching) =>
        find.descendant(of: find.byType(HomeScreen), matching: matching);
    reads.loanBook.add(
      LoanRead(CachedLoans([fixture()], date), isStale: false),
    );
    await tester.pumpAndSettle();
    expect(inScreen(find.text('Loading open requests…')), findsOneWidget);
    expect(inScreen(find.textContaining('0 open requests')), findsNothing);
    reads.requests.add([]);
    await tester.pumpAndSettle();
    expect(inScreen(find.textContaining('0 open requests')), findsOneWidget);
    reads.requests.addError(StateError('fixture network failure'));
    await tester.pumpAndSettle();
    expect(
      inScreen(find.text('Could not load open requests. Try again')),
      findsOneWidget,
    );
    expect(inScreen(find.textContaining('0 open requests')), findsNothing);
    await tester.tap(
      inScreen(find.text('Could not load open requests. Try again')),
    );
    expect(reads.requestRetries, 1);
  });

  testWidgets('confirmed request explains loan loading, missing and error', (
    tester,
  ) async {
    final reads = await _open(tester, '/requests', fakeLoanBook: true);
    Finder inScreen(Finder matching) =>
        find.descendant(of: find.byType(RequestsScreen), matching: matching);
    reads.requests.add([
      LoanRequest(
        id: 'request-1',
        offerId: _offer.id,
        lenderId: 'lender',
        borrowerId: 'borrower',
        borrowerName: 'Abel',
        termsSnapshot: _offer.terms,
        createdAt: date,
        status: RequestStatus.confirmed,
      ),
    ]);
    await tester.pump();
    expect(inScreen(find.byType(CircularProgressIndicator)), findsOneWidget);
    reads.loanBook.add(LoanRead(CachedLoans([], date), isStale: false));
    await tester.pumpAndSettle();
    expect(
      inScreen(find.text('Confirmed loan unavailable. Refresh')),
      findsOneWidget,
    );
    reads.loanBook.add(
      LoanRead(CachedLoans([fixture()], date), isStale: false),
    );
    await tester.pumpAndSettle();
    expect(inScreen(find.text('View confirmed loan')), findsOneWidget);
    reads.loanBook.addError(StateError('fixture network failure'));
    await tester.pumpAndSettle();
    expect(
      inScreen(find.text('Could not load the confirmed loan')),
      findsOneWidget,
    );
    final retry = inScreen(find.text('Try again'));
    await tester.ensureVisible(retry);
    await tester.tap(retry);
    expect(reads.loanRetries, 1);
  });
}

Future<_RemoteReads> _open(
  WidgetTester tester,
  String path, {
  bool fakeLoanBook = false,
}) async {
  final reads = _RemoteReads();
  addTearDown(reads.close);
  final fixtureLoanBook = StreamProvider<LoanRead>(
    (ref) => reads.loanBook.stream,
  );
  final container = ProviderContainer(
    overrides: [
      remoteLendingReadsProvider.overrideWithValue(reads),
      retryRequestsProvider.overrideWithValue(() => reads.requestRetries++),
      refreshLoansProvider.overrideWithValue(() => reads.loanRetries++),
      if (fakeLoanBook)
        visibleLoanBookProvider.overrideWith(
          (ref) => ref.watch(fixtureLoanBook),
        ),
    ],
  );
  addTearDown(container.dispose);
  await container
      .read(authProvider.notifier)
      .signIn('abel@demo.test', 'demo1234');
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const PeerLendApp()),
  );
  container.read(routerProvider).go(path);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  return reads;
}

class _RemoteReads extends Fake implements LendingReads {
  int requestRetries = 0;
  int loanRetries = 0;
  final offers = StreamController<List<Offer>>.broadcast();
  final offer = StreamController<Offer?>.broadcast();
  final requests = StreamController<List<LoanRequest>>.broadcast();
  final loanBook = StreamController<LoanRead>.broadcast();

  @override
  Stream<List<Offer>> watchOffers(String uid) => offers.stream;

  @override
  Stream<Offer?> watchOffer(String id) => offer.stream;

  @override
  Stream<List<LoanRequest>> watchRequests(String uid) => requests.stream;

  Future<void> close() async {
    await offers.close();
    await offer.close();
    await requests.close();
    await loanBook.close();
  }
}
