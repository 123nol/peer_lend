import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/core/router/app_router.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/features/offers/domain/repayment_preview_repository.dart';
import 'package:peer_lend/features/offers/presentation/repayment_preview_provider.dart';
import 'package:peer_lend/main.dart';

class _FakePreviewRepository implements RepaymentPreviewRepository {
  (int, int, int)? lastRequest;

  @override
  Future<RepaymentPreview> preview({
    required int principalMinor,
    required int annualRateBps,
    required int months,
  }) async {
    lastRequest = (principalMinor, annualRateBps, months);
    return const RepaymentPreview(
      totalMinor: 103000,
      installmentsMinor: [34333, 34333, 34334],
    );
  }
}

void main() {
  testWidgets('Preview repayment sends the terms and shows the total',
      (tester) async {
    final fake = _FakePreviewRepository();
    final container = ProviderContainer(overrides: [
      repaymentPreviewRepositoryProvider.overrideWithValue(fake),
    ]);
    addTearDown(container.dispose);

    container.read(authProvider.notifier).signIn('abel@demo.test', 'demo1234');
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const PeerLendApp(),
    ));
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
}