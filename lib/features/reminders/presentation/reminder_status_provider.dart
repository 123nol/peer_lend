// Generated with OpenAI Codex; student review and individual explanation pending.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/lending_providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../settings/presentation/preferences_controller.dart';
import '../data/device_reminder_service.dart';
import '../domain/repayment_reminders.dart';

/// The router keeps this active for the complete app session. It observes the
/// same account-scoped loan snapshots displayed by Home and Loan Detail.
final reminderStatusProvider = FutureProvider<ReminderStatus>((ref) {
  // Loading (or an unresolved session error) is not a confirmed sign-out.
  if (ref.watch(usesPersistentAuthProvider)) {
    final session = ref.watch(persistentSessionProvider);
    if (session.isLoading || session.hasError) {
      return ReminderStatus.waitingForLoans;
    }
  }
  final uid = ref.watch(authProvider.select((user) => user?.id));
  final enabled = ref.watch(preferencesProvider.select((p) => p.reminders));
  List<DateTime>? triggerTimes;
  if (uid != null && enabled) {
    final read = ref.watch(visibleLoanBookProvider);
    final loaded = read.asData?.value;
    if (loaded != null && !loaded.isStale) {
      triggerTimes = repaymentReminderTimes(
        uid: uid,
        loans: loaded.snapshot.loans,
        now: DateTime.now(),
      );
    }
  }
  return ref
      .watch(reminderCoordinatorProvider)
      .reconcile(uid: uid, enabled: enabled, triggerTimes: triggerTimes);
});
