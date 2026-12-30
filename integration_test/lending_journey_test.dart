import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:peer_lend/core/router/app_router.dart';
import 'package:peer_lend/core/data/authenticated_api.dart';
import 'package:peer_lend/core/providers/lending_providers.dart';
import 'package:peer_lend/features/reminders/data/device_reminder_service.dart';
import 'package:peer_lend/features/reminders/domain/repayment_reminders.dart';
import 'package:peer_lend/features/repayments/domain/private_receipt.dart';
import 'package:peer_lend/features/repayments/presentation/private_receipt_providers.dart';
import 'package:peer_lend/features/offers/data/http_repayment_preview_repository.dart';
import 'package:peer_lend/features/offers/presentation/repayment_preview_provider.dart';
import 'package:peer_lend/features/requests/presentation/request_controller.dart';
import 'package:peer_lend/main.dart';

const _lenderEmail = 'sara@demo.test';
const _borrowerEmail = 'abel@demo.test';
const _password = 'demo1234';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('S1 signs in, corrects a credential error, and signs out', (
    tester,
  ) async {
    await _start(tester);
    await _signIn(tester, _borrowerEmail, password: 'incorrect');
    expect(find.text('Email or password is incorrect.'), findsOneWidget);

    await _signIn(tester, _borrowerEmail);
    expect(find.text('Hello, Abel.'), findsOneWidget);

    await _signOut(tester);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('S2 validates and publishes a lender offer', (tester) async {
    final previewRequests = <http.Request>[];
    await _start(
      tester,
      email: _lenderEmail,
      onPreviewRequest: previewRequests.add,
    );
    await _tap(tester, 'Offers');
    await _tap(tester, 'Create offer');
    await _enter(tester, 'Principal amount (ETB)', '0');
    await _tap(tester, 'Publish offer');
    expect(find.text('Enter an amount from 1 to 1,000,000'), findsOneWidget);

    await _enter(tester, 'Principal amount (ETB)', '1000');
    await _enter(tester, 'Annual interest rate (%)', '12');
    await _enter(tester, 'Repayment term (months)', '3');
    final previewButton = find.text('Preview repayment');
    await tester.ensureVisible(previewButton);
    await tester.tap(previewButton);
    final total = find.text('Total repayment: 1030.00 birr');
    // Check the preview while its snackbar is visible.
    for (var frame = 0; frame < 12 && total.evaluate().isEmpty; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(previewRequests, hasLength(1));
    expect(jsonDecode(previewRequests.single.body), {
      'principalMinor': 100000,
      'annualRateBps': 1200,
      'months': 3,
    });
    expect(total, findsOneWidget);
    await _tap(tester, 'Publish offer');
    expect(find.text('A closer look.'), findsOneWidget);
    expect(find.text('Edit offer'), findsOneWidget);
  });

  testWidgets('S3 browses terms and requests an offer as the borrower', (
    tester,
  ) async {
    await _start(tester, email: _borrowerEmail);
    await _tap(tester, 'Offers');
    await _tapFinder(tester, find.text('View offer').first);
    expect(find.text('Repayment preview'), findsOneWidget);
    expect(find.text('Total repayment: 1030.00 ETB'), findsOneWidget);

    await _tap(tester, 'Send request');
    expect(find.text('Your request'), findsOneWidget);
    expect(find.text('Waiting for the other participant.'), findsOneWidget);
  });

  testWidgets('S4 opens the loan only after both participants agree', (
    tester,
  ) async {
    final app = await _start(tester, email: _borrowerEmail);
    app.read(requestsProvider.notifier).send('offer-1');
    await _switchAccount(tester, _lenderEmail);
    await _tap(tester, 'Requests');
    expect(find.text('From Abel'), findsOneWidget);
    await _tap(tester, 'Approve');
    expect(find.text('Confirm terms & create loan'), findsNothing);

    await _switchAccount(tester, _borrowerEmail);
    await _tap(tester, 'Requests');
    await _tap(tester, 'Confirm terms & create loan');
    expect(find.text('Every step, in view.'), findsOneWidget);
    expect(find.text('1030.00 ETB'), findsWidgets);
  });

  testWidgets('S5 reduces the balance when the other participant confirms', (
    tester,
  ) async {
    final app = await _start(tester, email: _borrowerEmail);
    await _openDemoLoan(tester, app);
    expect(find.text('686.67 ETB'), findsOneWidget);
    await _tap(tester, 'Record repayment');
    await _tapFinder(tester, find.byType(DropdownButtonFormField<String>));
    await _tapFinder(
      tester,
      find.textContaining('343.33 ETB').hitTestable().first,
    );
    await _enter(tester, 'Amount (ETB)', '10');
    await _enter(tester, 'Payment date', '2025-01-01');
    await _tap(tester, 'Save repayment record');
    expect(find.text('686.67 ETB'), findsOneWidget);
    expect(find.text('Confirm repayment'), findsNothing);

    await _switchAccount(tester, _lenderEmail);
    await _openDemoLoan(tester, app);
    await _tap(tester, 'Confirm repayment');
    expect(find.text('676.67 ETB'), findsOneWidget);
  });

  // These browser journeys deliberately replace native services with fixtures.
  // They do not establish physical camera/alarm or live AI provider success.
  testWidgets('S6 denied reminder permission keeps due dates available', (
    tester,
  ) async {
    final reminders = _DeniedReminderService();
    final app = await _start(
      tester,
      email: _borrowerEmail,
      reminders: reminders,
    );
    await _tap(tester, 'Settings');
    final toggle = find.widgetWithText(SwitchListTile, 'Repayment reminders');
    await _tapFinder(tester, toggle);
    expect(reminders.requests, 1);
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    expect(find.textContaining('Notifications are blocked'), findsOneWidget);
    expect(reminders.scheduled, isEmpty);

    await _openDemoLoan(tester, app);
    expect(find.text('Every step, in view.'), findsOneWidget);
    expect(find.textContaining('343.33 ETB'), findsWidgets);

    await _tap(tester, 'Settings');
    await _tapFinder(tester, toggle);
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(reminders.scheduled, isEmpty);
  });

  testWidgets(
    'S7 saves private receipt for recorder and clears it at sign-out',
    (tester) async {
      final app = await _start(
        tester,
        email: _borrowerEmail,
        camera: const _ReceiptCamera(),
      );
      await _openDemoLoan(tester, app);
      await _tap(tester, 'Record repayment');
      await _tapFinder(tester, find.byType(DropdownButtonFormField<String>));
      await _tapFinder(
        tester,
        find.textContaining('343.33 ETB').hitTestable().first,
      );
      await _enter(tester, 'Amount (ETB)', '10');
      await _enter(tester, 'Payment date', '2025-01-01');
      await _enter(
        tester,
        'Private receipt note (optional)',
        'Fictional receipt',
      );
      await _tap(tester, 'Capture receipt');
      expect(find.text('Photo attached to this draft.'), findsOneWidget);
      await _tap(tester, 'Save repayment record');
      expect(find.text('Fictional receipt'), findsOneWidget);
      expect(
        find.text('Private receipt · only on this device'),
        findsOneWidget,
      );

      await _switchAccount(tester, _lenderEmail);
      await _openDemoLoan(tester, app);
      expect(find.text('Fictional receipt'), findsNothing);
      expect(find.text('Confirm repayment'), findsOneWidget);
      await _switchAccount(tester, _borrowerEmail);
      await _openDemoLoan(tester, app);
      expect(find.text('Fictional receipt'), findsNothing);
    },
  );

  testWidgets('S8 consent gates AI and failure leaves deterministic schedule', (
    tester,
  ) async {
    final requests = <http.Request>[];
    const response =
        'Simple interest uses the original amount. The final payment includes rounding.';
    final client = MockClient((request) async {
      requests.add(request);
      if (requests.length == 1) {
        return http.Response(
          jsonEncode({'source': 'ai', 'explanation': response}),
          200,
        );
      }
      return http.Response('{"error":"explanation_unavailable"}', 503);
    });
    addTearDown(client.close);
    final app = await _start(
      tester,
      email: _borrowerEmail,
      explanationApi: AuthenticatedApi(
        client,
        Uri.parse('https://peer-lend.example.test/'),
        () async => 'fictional-token',
      ),
    );
    app.read(routerProvider).go('/offers/offer-1/explanation');
    await tester.pumpAndSettle();
    final consent = find.widgetWithText(
      SwitchListTile,
      'Allow AI explanations',
    );
    expect(requests, isEmpty);
    await _tapFinder(tester, consent);
    expect(requests, hasLength(1));
    expect(requests.single.url.path, '/explanations');
    expect(jsonDecode(requests.single.body), {
      'consent': true,
      'principalMinor': 100000,
      'annualRateBps': 1200,
      'months': 3,
    });
    expect(find.text(response), findsOneWidget);
    expect(find.textContaining('AI-selected wording'), findsOneWidget);

    await _tapFinder(tester, consent);
    expect(find.text(response), findsNothing);
    expect(requests, hasLength(1));
    await _tapFinder(tester, consent);
    expect(requests, hasLength(2));
    expect(find.textContaining('AI unavailable'), findsOneWidget);
    expect(find.text('Calculated schedule'), findsOneWidget);
    await _tap(tester, 'Retry explanation');
    expect(requests, hasLength(3));
    await _tapFinder(tester, consent);
    expect(requests, hasLength(3));
    expect(find.textContaining('AI unavailable'), findsNothing);
    expect(find.text('Calculated schedule'), findsOneWidget);
  });
}

Future<ProviderContainer> _start(
  WidgetTester tester, {
  String? email,
  void Function(http.Request)? onPreviewRequest,
  ReminderService? reminders,
  ReceiptCamera? camera,
  AuthenticatedApi? explanationApi,
}) async {
  tester.testTextInput.register();
  addTearDown(tester.testTextInput.unregister);
  final app = ProviderContainer(
    overrides: [
      if (reminders != null)
        reminderServiceProvider.overrideWithValue(reminders),
      if (camera != null) receiptCameraProvider.overrideWithValue(camera),
      if (explanationApi != null)
        authenticatedApiProvider.overrideWithValue(explanationApi),
      repaymentPreviewRepositoryProvider.overrideWith((ref) {
        final client = MockClient((request) async {
          onPreviewRequest?.call(request);
          return http.Response(
            '{"totalMinor":103000,"installmentsMinor":[34333,34333,34334]}',
            200,
          );
        });
        ref.onDispose(client.close);
        return HttpRepaymentPreviewRepository(
          client,
          Uri.parse('https://peer-lend.example.test/repayment-preview'),
        );
      }),
    ],
  );
  addTearDown(app.dispose);
  final router = app.read(routerProvider);
  router.go('/home');
  await tester.pumpWidget(
    UncontrolledProviderScope(container: app, child: const PeerLendApp()),
  );
  await tester.pumpAndSettle();
  if (email != null) await _signIn(tester, email);
  return app;
}

Future<void> _signIn(
  WidgetTester tester,
  String email, {
  String password = _password,
}) async {
  await _enter(tester, 'Email', email);
  await _enter(tester, 'Password', password);
  await _tap(tester, 'Sign in');
}

Future<void> _signOut(WidgetTester tester) async {
  await _tap(tester, 'Settings');
  await _tap(tester, 'Sign out');
}

Future<void> _switchAccount(WidgetTester tester, String email) async {
  await _signOut(tester);
  await _signIn(tester, email);
}

Future<void> _openDemoLoan(WidgetTester tester, ProviderContainer app) async {
  app.read(routerProvider).go('/loans/loan-demo');
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String label, String value) async {
  final field = find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  );
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String text) =>
    _tapFinder(tester, find.text(text));

Future<void> _tapFinder(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

class _DeniedReminderService implements ReminderService {
  int requests = 0;
  List<DateTime> scheduled = [];
  @override
  Future<ReminderPermission> permission({bool request = false}) async {
    if (request) requests++;
    return ReminderPermission.denied;
  }

  @override
  Future<bool> ownsSchedule(String uid) async => false;
  @override
  Future<void> replace(List<DateTime> triggerTimes, {String? owner}) async {
    scheduled = List.of(triggerTimes);
  }
}

class _ReceiptCamera implements ReceiptCamera {
  const _ReceiptCamera();
  @override
  Future<ReceiptCapture> capture() async => ReceiptCapture(
    CaptureStatus.captured,
    photo: base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l2cAAAAASUVORK5CYII=',
    ),
  );
  @override
  Future<bool> openPermissionSettings() async => true;
}
