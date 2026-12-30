import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/features/reminders/data/device_reminder_service.dart';
import 'package:peer_lend/features/reminders/domain/repayment_reminders.dart';
import 'package:peer_lend/main.dart';

void main() {
  testWidgets('permission denial is shown without losing the preference', (
    tester,
  ) async {
    final service = _DeniedReminders();
    final container = ProviderContainer(overrides: [
      reminderServiceProvider.overrideWithValue(service),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PeerLendApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue as Abel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    final toggle = find.widgetWithText(SwitchListTile, 'Repayment reminders');
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(service.requests, 1);
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    expect(find.textContaining('Notifications are blocked'), findsOneWidget);
    expect(find.textContaining('Due dates remain visible'), findsWidgets);
    expect(service.scheduled, isEmpty);

    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(service.scheduled, isEmpty);
  });
}

class _DeniedReminders implements ReminderService {
  int requests = 0;
  List<DateTime> scheduled = [];

  @override
  Future<ReminderPermission> permission({bool request = false}) async {
    if (request) requests++;
    return ReminderPermission.denied;
  }

  @override
  Future<void> replace(List<DateTime> triggerTimes) async {
    scheduled = List.of(triggerTimes);
  }
}
