import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/core/router/app_router.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/features/offers/domain/repayment_preview_repository.dart';
import 'package:peer_lend/features/offers/presentation/repayment_preview_provider.dart';
import 'package:peer_lend/main.dart';

class _FakePreviewRepository implements RepaymentPreviewRepository {
  _FakePreviewRepository([this.response]);

  Future<RepaymentPreview>? response;
  (int, int, int)? lastRequest;

  @override
  Future<RepaymentPreview> preview({
    required int principalMinor,
    required int annualRateBps,
    required int months,
  }) async {
    lastRequest = (principalMinor, annualRateBps, months);
    return response ??
        const RepaymentPreview(
          totalMinor: 103000,
          installmentsMinor: [34333, 34333, 34334],
        );
  }
}

void main() {
  testWidgets('Preview repayment sends the terms and shows the total', (
    tester,
  ) async {
    final fake = _FakePreviewRepository();
    final container = ProviderContainer(
      overrides: [repaymentPreviewRepositoryProvider.overrideWithValue(fake)],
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

    container.read(routerProvider).go('/offers/new');
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '1000');
    await tester.enterText(fields.at(1), '12');
    await tester.enterText(fields.at(2), '3');

    final button = find.text('Preview repayment');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(fake.lastRequest, (100000, 1200, 3));
    expect(find.textContaining(RegExp(r'1,?030\.00')), findsOneWidget);
  });

  testWidgets('a timed out preview can be retried with the same terms', (
    tester,
  ) async {
    final first = Completer<RepaymentPreview>();
    final fake = _FakePreviewRepository(first.future);
    final container = ProviderContainer(
      overrides: [repaymentPreviewRepositoryProvider.overrideWithValue(fake)],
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
    container.read(routerProvider).go('/offers/new');
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '1000');
    await tester.enterText(fields.at(1), '12');
    final preview = find.text('Preview repayment');
    await tester.ensureVisible(preview);
    await tester.tap(preview);
    await tester.pump();
    first.completeError(TimeoutException('Service waking up'));
    await tester.pumpAndSettle();
    expect(find.textContaining('still be starting'), findsOneWidget);

    fake.response = null;
    fake.lastRequest = null;
    await tester.tap(find.text('Retry preview'));
    await tester.pumpAndSettle();
    expect(fake.lastRequest, (100000, 1200, 3));
    expect(find.textContaining('1030.00'), findsOneWidget);
  });

  testWidgets('editing terms during preview discards the old response', (
    tester,
  ) async {
    final reply = Completer<RepaymentPreview>();
    final container = ProviderContainer(
      overrides: [
        repaymentPreviewRepositoryProvider.overrideWithValue(
          _FakePreviewRepository(reply.future),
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
    container.read(routerProvider).go('/offers/new');
    await tester.pumpAndSettle();

    final amount = find.byType(TextFormField).first;
    await tester.enterText(amount, '1000');
    final preview = find.text('Preview repayment');
    await tester.ensureVisible(preview);
    await tester.tap(preview);
    await tester.pump();
    expect(find.text('Loading preview…'), findsOneWidget);

    await tester.enterText(amount, '2000');
    reply.complete(
      const RepaymentPreview(totalMinor: 100000, installmentsMinor: [100000]),
    );
    await tester.pumpAndSettle();

    expect(find.text('Preview repayment'), findsOneWidget);
    expect(find.textContaining('Total repayment:'), findsNothing);
  });
}
