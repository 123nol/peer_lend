import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/core/router/app_router.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/main.dart';

// Host fixture checks do not claim physical Android or TalkBack evidence.
void main() {
  const signedInRoutes = {
    '/home': 'Hello, Abel.',
    '/offers': 'Find your next step.',
    '/offers/new': 'Make an offer.',
    '/offers/offer-1': 'A closer look.',
    '/offers/offer-1/explanation': 'Understand the numbers.',
    '/requests': 'A shared decision.',
    '/loans/loan-demo': 'Every step, in view.',
    '/loans/loan-demo/repayments/new': 'Record a repayment.',
    '/settings': 'Make yourself at home.',
  };
  for (final width in [360.0, 900.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('signed-in routes fit at $width dp, $scale text scale', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final container = ProviderContainer();
        addTearDown(container.dispose);
        await container
            .read(authProvider.notifier)
            .signIn('abel@demo.test', 'demo1234');
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: const PeerLendApp(),
            ),
          );
          await tester.pumpAndSettle();
          final router = container.read(routerProvider);
          for (final entry in signedInRoutes.entries) {
            router.go(entry.key);
            await tester.pumpAndSettle();
            expect(find.text(entry.value), findsOneWidget, reason: entry.key);
            expect(tester.takeException(), isNull, reason: entry.key);
            await _auditVisibleControls(tester, entry.value, entry.key, scale);
          }
          await container
              .read(authProvider.notifier)
              .signIn('sara@demo.test', 'demo1234');
          router.go('/offers/offer-1/edit');
          await tester.pumpAndSettle();
          expect(find.text('Edit your offer.'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await _auditVisibleControls(
            tester,
            'Edit your offer.',
            '/offers/offer-1/edit',
            scale,
          );
        } finally {
          handle.dispose();
        }
      });
      testWidgets('auth routes fit at $width dp, $scale text scale', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: const PeerLendApp(),
            ),
          );
          await tester.pumpAndSettle();
          final router = container.read(routerProvider);
          for (final entry in {
            '/sign-in': 'Welcome back',
            '/register': 'Create your demo account',
            '/recovery': 'Account recovery',
          }.entries) {
            final route = entry.key;
            router.go(route);
            await tester.pumpAndSettle();
            expect(find.text(entry.value), findsOneWidget, reason: route);
            expect(tester.takeException(), isNull, reason: route);
            await _auditVisibleControls(tester, entry.value, route, scale);
          }
        } finally {
          handle.dispose();
        }
      });
    }
  }
}

Future<void> _auditVisibleControls(
  WidgetTester tester,
  String title,
  String route,
  double scale,
) async {
  final scroll = Scrollable.maybeOf(tester.element(find.text(title).first));
  final position = scroll?.position;
  // Sample the initial, middle and bottom viewport of the route, where present.
  for (final fraction in [0.0, 0.5, 1.0]) {
    if (position != null) {
      position.jumpTo(position.maxScrollExtent * fraction);
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull, reason: '$route at $fraction');
    await expectLater(
      tester,
      meetsGuideline(labeledTapTargetGuideline),
      reason: '$route at $fraction',
    );
    if (scale == 1) {
      await expectLater(
        tester,
        meetsGuideline(textContrastGuideline),
        reason: '$route at $fraction',
      );
    }
  }
  if (position != null) {
    position.jumpTo(0);
    await tester.pumpAndSettle();
  }
}
