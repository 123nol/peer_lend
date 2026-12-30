// Generated with OpenAI Codex; student review and individual explanation pending.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/core/router/app_router.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/features/reminders/data/device_reminder_service.dart';
import 'package:peer_lend/features/reminders/domain/repayment_reminders.dart';
import 'package:peer_lend/main.dart';

void main() {
  testWidgets('permission denial is shown without losing the preference', (
    tester,
  ) async {
    final service = _DeniedReminders();
    final container = ProviderContainer(
      overrides: [reminderServiceProvider.overrideWithValue(service)],
    );
    addTearDown(container.dispose);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    container.read(authProvider.notifier).signIn('abel@demo.test', 'demo1234');
    container.read(routerProvider).go('/settings');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PeerLendApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Make yourself at home.'), findsOneWidget);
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
  Future<bool> ownsSchedule(String uid) async => false;

  @override
  Future<void> replace(List<DateTime> triggerTimes, {String? owner}) async {
    scheduled = List.of(triggerTimes);
  }
}
