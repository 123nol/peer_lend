import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/core/router/app_router.dart';
import 'package:peer_lend/core/theme/app_theme.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/features/repayments/presentation/repayment_controller.dart';

const offersRoute = '/offers';
const repaymentRoute = '/loans/loan-demo/repayments/new';

class _AuditApp extends ConsumerWidget {
  const _AuditApp({required this.scale});
  final double scale;
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    theme: buildTheme(),
    routerConfig: ref.watch(routerProvider),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
  );
}

Future<ProviderContainer> open(
  WidgetTester tester,
  String route, {
  double scale = 1,
}) async {
  tester.view.physicalSize = const Size(320, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await container
      .read(authProvider.notifier)
      .signIn('abel@demo.test', 'demo1234');
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: _AuditApp(scale: scale),
    ),
  );
  container.read(routerProvider).go(route);
  await tester.pumpAndSettle();
  return container;
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  final guidelines = {
    'Android touch targets': androidTapTargetGuideline,
    'iOS touch targets': iOSTapTargetGuideline,
    'tap target labels': labeledTapTargetGuideline,
    'text contrast': textContrastGuideline,
  };
  for (final route in [offersRoute, repaymentRoute]) {
    for (final entry in guidelines.entries) {
      testWidgets('$route — ${entry.key}', (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await open(tester, route);
          await expectLater(tester, meetsGuideline(entry.value));
          final control = route == offersRoute
              ? find.text('View offer').last
              : find.text('Save repayment record');
          await tester.ensureVisible(control);
          await tester.pumpAndSettle();
          await expectLater(tester, meetsGuideline(entry.value));
        } finally {
          handle.dispose();
        }
      });
    }
  }

  testWidgets('offers at 200% allow browsing and opening the correct offer', (
    tester,
  ) async {
    await open(tester, offersRoute, scale: 2);
    expect(tester.takeException(), isNull);
    await tap(tester, find.text('View offer').first);
    expect(find.text('A closer look.'), findsOneWidget);
    expect(find.text('1000.00 ETB'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('offer controls name their lending context', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await open(tester, offersRoute);
      await tester.ensureVisible(find.text('View offer').first);
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(
          'View offer from Sara, 1000.00 ETB, 3 months, 12.0% interest',
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('View offer').at(1));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(
          'View offer from Sara, 500.00 ETB, 2 months, 0.0% interest',
        ),
        findsOneWidget,
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets('repayment at 200% shows entire instalment and saves', (
    tester,
  ) async {
    final container = await open(tester, repaymentRoute, scale: 2);
    expect(tester.takeException(), isNull);
    final dropdown = find.byType(DropdownButtonFormField<String>);
    await tap(tester, dropdown);
    final option = find.textContaining('343.33 ETB').hitTestable().first;
    final paragraph = tester.renderObject<RenderParagraph>(option);
    final painter = TextPainter(
      text: paragraph.text,
      textDirection: paragraph.textDirection,
      textScaler: paragraph.textScaler,
    )..layout(maxWidth: paragraph.size.width);
    final expectedHeight = painter.height;
    painter.dispose();
    expect(
      paragraph.size.height,
      greaterThanOrEqualTo(expectedHeight),
      reason: 'Installment date and amount must fit visibly within the dropdown row.',
    );
    await tester.tap(option);
    await tester.pumpAndSettle();
    final amount = find.widgetWithText(TextFormField, 'Amount (ETB)');
    await tester.ensureVisible(amount);
    await tester.enterText(amount, '12.34');
    await tester.pump();
    final date = find.widgetWithText(TextFormField, 'Payment date');
    await tester.ensureVisible(date);
    await tester.enterText(date, '2025-01-01');
    await tester.pump();
    await tap(tester, find.text('Save repayment record'));
    expect(find.text('Every step, in view.'), findsOneWidget);
    expect(
      container
          .read(repaymentsProvider)
          .any((item) => item.amountMinor == 1234),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });
}
