// Generated with OpenAI Codex; student review and individual explanation pending.
import '../../loans/data/local/loan_snapshot.dart';
import '../../repayments/domain/repayment.dart';

enum ReminderPermission { granted, denied, unavailable }

enum ReminderStatus { off, scheduled, waitingForLoans, denied, unavailable }

/// Local trigger times and account identity are used only to reconcile alarms.
abstract interface class ReminderService {
  Future<ReminderPermission> permission({bool request = false});
  Future<bool> ownsSchedule(String uid);
  Future<void> replace(List<DateTime> triggerTimes, {String? owner});
}

/// One generic reminder at 9 a.m. local time per unpaid due day.
/// Confirmed partial payments still leave an outstanding instalment.
List<DateTime> repaymentReminderTimes({
  required String uid,
  required Iterable<LoanSnapshot> loans,
  required DateTime now,
}) {
  final times = <DateTime>{};
  for (final snapshot in loans) {
    final loan = snapshot.loan;
    if (uid != loan.borrowerId && uid != loan.lenderId) continue;
    for (final item in loan.instalments) {
      final paid = snapshot.repayments
          .where(
            (r) =>
                r.instalmentId == item.id &&
                r.status == ConfirmationStatus.confirmed,
          )
          .fold(0, (total, r) => total + r.amountMinor);
      if (paid >= item.amountMinor) {
        continue;
      }
      // Loan due dates represent calendar dates, not instants. Do not shift
      // a midnight UTC representation into the previous local day.
      final date = item.dueDate;
      final trigger = DateTime(date.year, date.month, date.day, 9);
      if (trigger.isAfter(now)) times.add(trigger);
    }
  }
  return times.toList()..sort();
}

/// Serializes device writes and blocks stale account work after sign-out.
class ReminderCoordinator {
  ReminderCoordinator(this.service);

  final ReminderService service;
  Future<void> _tail = Future.value();
  String? _account;
  String? _blockedAccount;
  String? _schedule;
  int _generation = 0;

  Future<ReminderStatus> reconcile({
    required String? uid,
    required bool enabled,
    required List<DateTime>? triggerTimes,
  }) {
    if (uid != _blockedAccount) _blockedAccount = null;
    final generation = ++_generation;
    final job = _tail.then((_) async {
      if (generation != _generation) return ReminderStatus.waitingForLoans;
      try {
        if (uid == null || !enabled || uid == _blockedAccount) {
          await service.replace(const []);
          _account = uid;
          _schedule = null;
          return ReminderStatus.off;
        }
        if (_account != uid) {
          // A fresh coordinator may be restoring the same persistent session.
          // Preserve an owned schedule until fresh loan data arrives; never
          // adopt an unowned or different account's device alarms.
          final ownsSchedule = await service.ownsSchedule(uid);
          if (generation != _generation) return ReminderStatus.waitingForLoans;
          if (!ownsSchedule) await service.replace(const []);
          _account = uid;
          _schedule = null;
        }
        if (generation != _generation) return ReminderStatus.waitingForLoans;
        final permission = await service.permission();
        if (generation != _generation) return ReminderStatus.waitingForLoans;
        if (permission != ReminderPermission.granted) {
          await service.replace(const []);
          _schedule = null;
          return permission == ReminderPermission.denied
              ? ReminderStatus.denied
              : ReminderStatus.unavailable;
        }
        if (triggerTimes == null) return ReminderStatus.waitingForLoans;
        final key = triggerTimes
            .map((item) => item.millisecondsSinceEpoch)
            .join(',');
        if (_schedule != key) {
          await service.replace(triggerTimes, owner: uid);
          _schedule = key;
        }
        return ReminderStatus.scheduled;
      } catch (_) {
        _schedule = null;
        return ReminderStatus.unavailable;
      }
    });
    _tail = job.then<void>((_) {});
    return job;
  }

  /// Called before persistent sign-out. Never let a queued refresh recreate
  /// the account's reminders once dismissal has started.
  Future<void> clearForSignOut(String uid) {
    _blockedAccount = uid;
    ++_generation;
    final job = _tail.then((_) async {
      try {
        await service.replace(const []);
      } catch (_) {
        // Never trap someone in their account because a device service failed.
        // The subsequent signed-out reconciliation will retry the clear.
      } finally {
        _account = null;
        _schedule = null;
      }
    });
    _tail = job.then<void>((_) {}, onError: (Object error) {});
    return job;
  }

  Future<ReminderPermission> requestPermission() async {
    try {
      return await service.permission(request: true);
    } catch (_) {
      return ReminderPermission.unavailable;
    }
  }
}
