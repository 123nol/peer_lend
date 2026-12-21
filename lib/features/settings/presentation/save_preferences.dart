// Drafted with ChatGPT. Student review and verification required before submission.
import '../../../core/widgets/ui.dart';
import 'preferences_controller.dart';

Future<void> savePreferences(
  BuildContext context,
  WidgetRef ref, {
  bool? reminders,
  bool? aiConsent,
}) async {
  try {
    await ref
        .read(preferencesProvider.notifier)
        .update(reminders: reminders, aiConsent: aiConsent);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Settings could not be saved on this device.'),
      ),
    );
  }
}
