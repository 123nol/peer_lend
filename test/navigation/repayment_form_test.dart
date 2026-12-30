import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/core/router/app_router.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/features/repayments/domain/repayment.dart';
import 'package:peer_lend/features/repayments/domain/private_receipt.dart';
import 'package:peer_lend/features/repayments/presentation/private_receipt_providers.dart';
import 'package:peer_lend/features/repayments/domain/repayment_commands.dart';
import 'package:peer_lend/features/repayments/presentation/repayment_commands_provider.dart';
import 'package:peer_lend/features/repayments/presentation/repayment_controller.dart';
import 'package:peer_lend/main.dart';

void main() {
  const route = '/loans/loan-demo/repayments/new';
  const loanRoute = '/loans/loan-demo';
  final amount = find.widgetWithText(TextFormField, 'Amount (ETB)');
  final date = find.widgetWithText(TextFormField, 'Payment date');
  final note = find.widgetWithText(
    TextFormField,
    'Shared repayment note (optional)',
  );
  final attach = find.text('Capture receipt');
  final privateNote = find.widgetWithText(
    TextFormField,
    'Private receipt note (optional)',
  );

  Future<ProviderContainer> open(
    WidgetTester tester, {
    RepaymentCommands? commands,
    ReceiptCamera? camera,
    String email = 'abel@demo.test',
    String initialRoute = route,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer(
      overrides: [
        receiptCameraProvider.overrideWithValue(
          camera ?? _FakeCamera(CaptureStatus.captured),
        ),
        if (commands != null)
          repaymentCommandsProvider.overrideWithValue(commands),
      ],
    );
    addTearDown(container.dispose);
    container.read(authProvider.notifier).signIn(email, 'demo1234');
    if (initialRoute == loanRoute) {
      container
          .read(repaymentRepositoryProvider)
          .save(
            Repayment(
              id: 'pending-payment',
              loanId: 'loan-demo',
              instalmentId: 'demo-1',
              amountMinor: 1200,
              recordedBy: 'borrower',
              recordedAt: DateTime(2026, 12, 20),
            ),
          );
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PeerLendApp(),
      ),
    );
    container.read(routerProvider).go(initialRoute);
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> fill(WidgetTester tester, {bool attachReceipt = true}) async {
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('343.33 ETB').hitTestable().first);
    await tester.pumpAndSettle();
    await tester.enterText(amount, '12.34');
    await tester.pump();
    await tester.ensureVisible(date);
    await tester.enterText(date, '2025-01-01');
    await tester.pump();
    await tester.ensureVisible(note);
    await tester.enterText(note, 'Sample repayment');
    await tester.pump();
    if (attachReceipt) {
      await tester.ensureVisible(privateNote);
      await tester.enterText(privateNote, 'Private evidence');
      await tester.pump();
      await tester.ensureVisible(attach);
      await tester.tap(attach);
      await tester.pumpAndSettle();
    }
  }

  testWidgets('draft values reach the in-memory repayment record', (
    tester,
  ) async {
    final container = await open(tester);
    await fill(tester);
    expect(find.text('Photo attached to this draft.'), findsOneWidget);

    final save = find.text('Save repayment record');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    final item = container
        .read(repaymentsProvider)
        .singleWhere((item) => item.id != 'repayment-demo');
    expect(item.loanId, 'loan-demo');
    expect(item.instalmentId, 'demo-1');
    expect(item.amountMinor, 1234);
    expect(item.recordedAt, DateTime(2025, 1, 1));
    expect(item.note, 'Sample repayment');
    expect(item.hasDemoReceipt, isFalse);
    final uid = container.read(authProvider)!.id;
    final saved = await container
        .read(receiptVaultProvider)
        .sessionFor(uid)!
        .read(item.loanId, item.id);
    expect(saved?.note, 'Private evidence');
    expect(saved?.photo, isNotNull);
    expect(find.text('Private evidence'), findsOneWidget);
    final delete = find.text('Delete private receipt');
    await tester.ensureVisible(delete);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(
      await container
          .read(receiptVaultProvider)
          .sessionFor(uid)!
          .read(item.loanId, item.id),
      isNull,
    );
    expect(item.status, ConfirmationStatus.pending);
    expect(find.text('Every step, in view.'), findsOneWidget);
  });

  testWidgets('a failed write preserves draft and retries the same operation', (
    tester,
  ) async {
    final commands = _PendingCommands();
    final container = await open(tester, commands: commands);
    await fill(tester);

    final save = find.text('Save repayment record');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();
    final saving = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Saving…'),
    );
    expect(saving.onPressed, isNull);
    expect(commands.operationIds, hasLength(1));
    expect(commands.recordedNotes, ['Sample repayment']);
    final receiptSession = container
        .read(receiptVaultProvider)
        .sessionFor(container.read(authProvider)!.id)!;
    expect(await receiptSession.read('loan-demo', 'recorded-payment'), isNull);
    expect(container.read(repaymentsProvider).single.id, 'repayment-demo');

    commands.pending.completeError(
      const RepaymentCommandFailure('Could not reach the repayment service.'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not reach the repayment service.'), findsOneWidget);
    expect(find.text('12.34'), findsOneWidget);
    expect(find.text('Sample repayment'), findsOneWidget);
    expect(find.text('Private evidence'), findsOneWidget);
    expect(find.text('Photo attached to this draft.'), findsOneWidget);
    expect(container.read(repaymentsProvider).single.id, 'repayment-demo');

    commands.pending = Completer<void>();
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();
    expect(commands.operationIds, [
      commands.operationIds.first,
      commands.operationIds.first,
    ]);
    commands.pending.complete();
    await tester.pumpAndSettle();
    final saved = await receiptSession.read('loan-demo', 'recorded-payment');
    expect(saved?.note, 'Private evidence');
    expect(saved?.photo, isNotNull);
    expect(commands.recordedNotes, ['Sample repayment', 'Sample repayment']);
    expect(find.text('Every step, in view.'), findsOneWidget);
    expect(container.read(repaymentsProvider).single.id, 'repayment-demo');
  });

  testWidgets('confirmation failure leaves the repayment pending', (
    tester,
  ) async {
    final commands = _PendingCommands();
    final container = await open(
      tester,
      commands: commands,
      email: 'sara@demo.test',
      initialRoute: loanRoute,
    );

    final confirm = find.text('Confirm repayment');
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pump();
    expect(commands.confirmations, [('loan-demo', 'pending-payment')]);
    final confirming = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Confirming…'),
    );
    expect(confirming.onPressed, isNull);
    commands.pending.completeError(
      const RepaymentCommandFailure('Could not reach the repayment service.'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not reach the repayment service.'), findsOneWidget);
    expect(find.text('Confirm repayment'), findsOneWidget);
    expect(
      container
          .read(repaymentsProvider)
          .singleWhere((item) => item.id == 'pending-payment')
          .status,
      ConfirmationStatus.pending,
    );
  });

  // Generated with ChatGPT; team review pending.
  for (final entry in {
    CaptureStatus.denied: 'Camera permission denied.',
    CaptureStatus.permanentlyDenied: 'Camera permission is disabled.',
    CaptureStatus.unavailable: 'No available camera.',
    CaptureStatus.cancelled: 'Capture cancelled.',
    CaptureStatus.failed: 'Could not capture the receipt.',
  }.entries) {
    testWidgets('camera ${entry.key.name} keeps private typed note usable', (
      tester,
    ) async {
      final container = await open(tester, camera: _FakeCamera(entry.key));
      await fill(tester);
      expect(find.textContaining(entry.value), findsOneWidget);
      expect(find.text('Private evidence'), findsOneWidget);
      expect(find.text('Remove photo'), findsNothing);
      expect(
        find.text('Open camera settings'),
        entry.key == CaptureStatus.permanentlyDenied
            ? findsOneWidget
            : findsNothing,
      );
      final save = find.text('Save repayment record');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      final item = container
          .read(repaymentsProvider)
          .singleWhere((r) => r.id != 'repayment-demo');
      expect(item.note, 'Sample repayment');
      final private = await container
          .read(receiptVaultProvider)
          .sessionFor(container.read(authProvider)!.id)!
          .read(item.loanId, item.id);
      expect(private?.note, 'Private evidence');
      expect(private?.photo, isNull);
    });
  }

  testWidgets('leaving the form discards the unsaved draft', (tester) async {
    final container = await open(tester);
    await fill(tester);
    final router = container.read(routerProvider);
    router.go(loanRoute);
    await tester.pumpAndSettle();
    router.go(route);
    await tester.pumpAndSettle();

    expect(find.text('12.34'), findsNothing);
    expect(find.text('2025-01-01'), findsNothing);
    expect(find.text('Sample repayment'), findsNothing);
    expect(find.text('Photo attached to this draft.'), findsNothing);
    expect(find.text('Private evidence'), findsNothing);
    expect(
      tester
          .state<FormFieldState<String>>(
            find.byType(DropdownButtonFormField<String>),
          )
          .value,
      isNull,
    );
    expect(container.read(repaymentsProvider).single.id, 'repayment-demo');
  });
}

class _PendingCommands implements RepaymentCommands {
  Completer<void> pending = Completer<void>();
  final operationIds = <String>[];
  final recordedNotes = <String>[];
  final confirmations = <(String, String)>[];

  @override
  Future<String> record({
    required String loanId,
    required String instalmentId,
    required int amountMinor,
    required String paymentDate,
    required String operationId,
    required String note,
  }) async {
    operationIds.add(operationId);
    recordedNotes.add(note);
    await pending.future;
    return 'recorded-payment';
  }

  @override
  Future<void> confirm({required String loanId, required String repaymentId}) {
    confirmations.add((loanId, repaymentId));
    return pending.future;
  }
}

class _FakeCamera implements ReceiptCamera {
  const _FakeCamera(this.status);
  final CaptureStatus status;

  @override
  Future<ReceiptCapture> capture() async => ReceiptCapture(
    status,
    photo: status == CaptureStatus.captured
        ? base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l2cAAAAASUVORK5CYII=',
          )
        : null,
  );

  @override
  Future<bool> openPermissionSettings() async => true;
}
