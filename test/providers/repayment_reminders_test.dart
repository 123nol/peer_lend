// Generated with OpenAI Codex; student review and individual explanation pending.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/features/auth/domain/app_user.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/features/loans/data/local/loan_snapshot.dart';
import 'package:peer_lend/features/loans/domain/loan.dart';
import 'package:peer_lend/features/offers/domain/offer.dart';
import 'package:peer_lend/features/reminders/data/device_reminder_service.dart';
import 'package:peer_lend/features/reminders/domain/repayment_reminders.dart';
import 'package:peer_lend/features/reminders/presentation/reminder_status_provider.dart';
import 'package:peer_lend/features/repayments/domain/repayment.dart';

void main() {
  final now = DateTime(2027, 1, 1, 10);
  final day2 = DateTime(2027, 1, 2, 9);
  final day3 = DateTime(2027, 1, 3, 9);

  test(
    'plans future unpaid due days only; deduplicates and scopes to account',
    () {
      final loan = LoanSnapshot(
        _loan('the-loan', 'borrower', [
          Instalment(id: 'past', dueDate: now, amountMinor: 100),
          Instalment(id: 'fully-paid', dueDate: day3, amountMinor: 100),
          Instalment(id: 'partially-paid', dueDate: day2, amountMinor: 100),
          Instalment(id: 'pending', dueDate: day2, amountMinor: 100),
        ]),
        [
          _payment('fully-paid', 100),
          _payment('partially-paid', 99),
          _payment('pending', 100, confirmed: false),
        ],
      );
      final unrelated = LoanSnapshot(
        _loan('other-loan', 'other-borrower', [
          Instalment(id: 'other', dueDate: day3, amountMinor: 100),
        ]),
        [],
      );
      expect(
        repaymentReminderTimes(
          uid: 'borrower',
          loans: [loan, unrelated],
          now: now,
        ),
        [day2],
      );
      expect(
        repaymentReminderTimes(uid: 'nobody', loans: [loan], now: now),
        isEmpty,
      );
    },
  );

  test('UTC midnight dates retain their calendar components', () {
    final loan = LoanSnapshot(
      _loan('the-loan', 'borrower', [
        Instalment(
          id: 'utc',
          dueDate: DateTime.utc(2027, 1, 2),
          amountMinor: 100,
        ),
      ]),
      [],
    );
    expect(repaymentReminderTimes(uid: 'borrower', loans: [loan], now: now), [
      day2,
    ]);
  });

  test(
    'reconciles changed due dates, dedupes and cancels on disable',
    () async {
      final service = _FakeReminders();
      final coordinator = ReminderCoordinator(service);
      Future<ReminderStatus> update(
        List<DateTime> dates, {
        bool enabled = true,
      }) => coordinator.reconcile(
        uid: 'borrower',
        enabled: enabled,
        triggerTimes: dates,
      );

      expect(await update([day2, day3]), ReminderStatus.scheduled);
      final initialCalls = service.replacements.length;
      expect(await update([day2, day3]), ReminderStatus.scheduled);
      expect(service.replacements.length, initialCalls);
      expect(service.pending, [day2, day3]);

      // A newly confirmed payment or a schedule change removes the old alarm.
      await update([day3]);
      expect(service.pending, [day3]);

      // Reopening with a new coordinator replaces the same device schedule.
      final reopened = ReminderCoordinator(service);
      await reopened.reconcile(
        uid: 'borrower',
        enabled: true,
        triggerTimes: [day3],
      );
      expect(service.pending, [day3]);

      await update([day3], enabled: false);
      expect(service.pending, isEmpty);
    },
  );

  test(
    'permission is requested explicitly; denial preserves in-app fallback',
    () async {
      final service = _FakeReminders()..result = ReminderPermission.denied;
      final coordinator = ReminderCoordinator(service);
      expect(
        await coordinator.reconcile(
          uid: 'borrower',
          enabled: true,
          triggerTimes: [day2],
        ),
        ReminderStatus.denied,
      );
      expect(service.requests, 0);
      expect(service.pending, isEmpty);
      expect(await coordinator.requestPermission(), ReminderPermission.denied);
      expect(service.requests, 1);
      service.result = ReminderPermission.unavailable;
      expect(
        await coordinator.reconcile(
          uid: 'borrower',
          enabled: true,
          triggerTimes: [day2],
        ),
        ReminderStatus.unavailable,
      );
      expect(service.pending, isEmpty);
    },
  );

  test(
    'sign-out cancels and a late refresh cannot restore old alarms',
    () async {
      final service = _FakeReminders();
      final coordinator = ReminderCoordinator(service);
      await coordinator.reconcile(
        uid: 'old',
        enabled: true,
        triggerTimes: [day2],
      );

      final permission = Completer<ReminderPermission>();
      service.nextPermission = permission;
      final oldRefresh = coordinator.reconcile(
        uid: 'old',
        enabled: true,
        triggerTimes: [day3],
      );
      await Future<void>.delayed(Duration.zero);
      final clear = coordinator.clearForSignOut('old');
      final late = coordinator.reconcile(
        uid: 'old',
        enabled: true,
        triggerTimes: [day2, day3],
      );
      permission.complete(ReminderPermission.granted);
      await oldRefresh;
      await clear;
      await late;
      expect(service.pending, isEmpty);

      await coordinator.reconcile(
        uid: 'another',
        enabled: true,
        triggerTimes: [day3],
      );
      expect(service.pending, [day3]);
    },
  );

  test('unavailable data does not overwrite an established schedule', () async {
    final service = _FakeReminders();
    final coordinator = ReminderCoordinator(service);
    await coordinator.reconcile(
      uid: 'borrower',
      enabled: true,
      triggerTimes: [day2],
    );
    expect(
      await coordinator.reconcile(
        uid: 'borrower',
        enabled: true,
        triggerTimes: null,
      ),
      ReminderStatus.waitingForLoans,
    );
    expect(service.pending, [day2]);
    await coordinator.reconcile(
      uid: 'different',
      enabled: true,
      triggerTimes: null,
    );
    expect(service.pending, isEmpty);
  });

  test(
    'fresh coordinator preserves a same-account schedule while offline',
    () async {
      final service = _FakeReminders();
      await ReminderCoordinator(service).reconcile(
        uid: 'borrower',
        enabled: true,
        triggerTimes: [day2],
      );
      final priorCalls = service.replacements.length;
      final restored = ReminderCoordinator(service);
      expect(
        await restored.reconcile(
          uid: 'borrower',
          enabled: true,
          triggerTimes: null,
        ),
        ReminderStatus.waitingForLoans,
      );
      expect(service.pending, [day2]);
      expect(service.replacements.length, priorCalls);
      await restored.reconcile(
        uid: 'borrower',
        enabled: true,
        triggerTimes: [day3],
      );
      expect(service.pending, [day3]);
      await restored.clearForSignOut('borrower');
      expect(service.pending, isEmpty);
      expect(service.owner, isNull);
    },
  );

  test(
    'fresh coordinator never adopts a different or unknown schedule',
    () async {
      for (final owner in ['old', null]) {
        final service = _FakeReminders()
          ..pending = [day2]
          ..owner = owner;
        expect(
          await ReminderCoordinator(service).reconcile(
            uid: 'new',
            enabled: true,
            triggerTimes: null,
          ),
          ReminderStatus.waitingForLoans,
        );
        expect(service.pending, isEmpty);
        expect(service.owner, isNull);
      }
    },
  );

  test(
    'session restoration loading is not a confirmed sign-out',
    () async {
      final session = StreamController<AppUser?>();
      addTearDown(session.close);
      final service = _FakeReminders()
        ..pending = [day2]
        ..owner = 'borrower';
      final container = ProviderContainer(
        overrides: [
          reminderServiceProvider.overrideWithValue(service),
          usesPersistentAuthProvider.overrideWithValue(true),
          persistentSessionProvider.overrideWith((ref) => session.stream),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(reminderStatusProvider, (_, _) {});
      addTearDown(subscription.close);
      expect(
        await container.read(reminderStatusProvider.future),
        ReminderStatus.waitingForLoans,
      );
      expect(service.pending, [day2]);
      expect(service.replacements, isEmpty);

      // An explicit signed-out snapshot, unlike loading, clears the device.
      session.add(null);
      await Future<void>.delayed(Duration.zero);
      await container.pump();
      expect(
        await container.read(reminderStatusProvider.future),
        ReminderStatus.off,
      );
      expect(service.pending, isEmpty);
      expect(service.owner, isNull);
    },
  );

  test('platform scheduling failure is reported as unavailable', () async {
    final service = _FakeReminders()..failScheduling = true;
    final coordinator = ReminderCoordinator(service);
    expect(
      await coordinator.reconcile(
        uid: 'borrower',
        enabled: true,
        triggerTimes: [day2],
      ),
      ReminderStatus.unavailable,
    );
  });
}

Loan _loan(String id, String borrower, List<Instalment> instalments) => Loan(
  id: id,
  requestId: 'request',
  lenderId: 'lender',
  borrowerId: borrower,
  termsSnapshot: const LoanTerms(
    principalMinor: 400,
    annualRateBps: 0,
    termMonths: 4,
  ),
  startDate: DateTime(2026, 12, 1),
  instalments: instalments,
);

Repayment _payment(String id, int minor, {bool confirmed = true}) => Repayment(
  id: 'payment-$id',
  loanId: 'the-loan',
  instalmentId: id,
  amountMinor: minor,
  recordedBy: 'borrower',
  recordedAt: DateTime(2027, 1, 1),
  status: confirmed ? ConfirmationStatus.confirmed : ConfirmationStatus.pending,
);

class _FakeReminders implements ReminderService {
  ReminderPermission result = ReminderPermission.granted;
  Completer<ReminderPermission>? nextPermission;
  bool failScheduling = false;
  int requests = 0;
  List<DateTime> pending = [];
  String? owner;
  final replacements = <List<DateTime>>[];

  @override
  Future<ReminderPermission> permission({bool request = false}) async {
    if (request) requests++;
    final pendingPermission = nextPermission;
    nextPermission = null;
    return pendingPermission == null ? result : await pendingPermission.future;
  }

  @override
  Future<bool> ownsSchedule(String uid) async => owner == uid;

  @override
  Future<void> replace(List<DateTime> triggerTimes, {String? owner}) async {
    if (failScheduling && triggerTimes.isNotEmpty) {
      throw StateError('Fake platform error');
    }
    pending = List.of(triggerTimes);
    this.owner = triggerTimes.isEmpty ? null : owner;
    replacements.add(pending);
  }
}
