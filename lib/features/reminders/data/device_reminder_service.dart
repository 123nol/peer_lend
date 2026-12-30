// Generated with OpenAI Codex; student review and individual explanation pending.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/repayment_reminders.dart';

final reminderServiceProvider = Provider<ReminderService>((ref) {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return const AndroidReminderService();
  }
  return const UnavailableReminderService();
});

final reminderCoordinatorProvider = Provider<ReminderCoordinator>(
  (ref) => ReminderCoordinator(ref.watch(reminderServiceProvider)),
);

class AndroidReminderService implements ReminderService {
  const AndroidReminderService();

  static const _channel = MethodChannel('peer_lend/reminders');

  @override
  Future<ReminderPermission> permission({bool request = false}) async {
    try {
      final result = await _channel.invokeMethod<String>(
        request ? 'requestPermission' : 'permission',
      );
      return switch (result) {
        'granted' => ReminderPermission.granted,
        'denied' => ReminderPermission.denied,
        _ => ReminderPermission.unavailable,
      };
    } on MissingPluginException {
      return ReminderPermission.unavailable;
    }
  }

  @override
  Future<bool> ownsSchedule(String uid) async {
    try {
      return await _channel.invokeMethod<bool>('ownsSchedule', uid) ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> replace(List<DateTime> triggerTimes, {String? owner}) async {
    try {
      await _channel.invokeMethod<void>('replace', {
        'owner': owner,
        'times': triggerTimes
            .map((date) => date.millisecondsSinceEpoch)
            .toList(),
      });
    } on MissingPluginException {
      // Flutter unit/widget tests and non-embedded runners have no native
      // channel. Clearing is safe; never claim device scheduling succeeded.
      if (triggerTimes.isNotEmpty) rethrow;
    }
  }
}

class UnavailableReminderService implements ReminderService {
  const UnavailableReminderService();

  @override
  Future<ReminderPermission> permission({bool request = false}) async =>
      ReminderPermission.unavailable;

  @override
  Future<bool> ownsSchedule(String uid) async => false;

  @override
  Future<void> replace(List<DateTime> triggerTimes, {String? owner}) async {}
}
