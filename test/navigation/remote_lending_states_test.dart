import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/core/data/firestore_lending_reads.dart';
import 'package:peer_lend/core/providers/lending_providers.dart';
import 'package:peer_lend/core/router/app_router.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/features/offers/domain/offer.dart';
import 'package:peer_lend/features/requests/domain/loan_request.dart';
import 'package:peer_lend/main.dart';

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
}

Future<_RemoteReads> _open(WidgetTester tester, String path) async {
  final reads = _RemoteReads();
  addTearDown(reads.close);
  final container = ProviderContainer(
    overrides: [remoteLendingReadsProvider.overrideWithValue(reads)],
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
  final offers = StreamController<List<Offer>>.broadcast();
  final offer = StreamController<Offer?>.broadcast();
  final requests = StreamController<List<LoanRequest>>.broadcast();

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
  }
}
