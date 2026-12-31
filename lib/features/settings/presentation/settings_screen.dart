import '../../../core/providers/demo_mode.dart';
import '../../../core/widgets/ui.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../explanations/presentation/explanation_consent.dart';
import '../../reminders/data/device_reminder_service.dart';
import '../../reminders/domain/repayment_reminders.dart';
import '../../reminders/presentation/reminder_status_provider.dart';
import 'preferences_controller.dart';
import 'save_preferences.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider);
    final mode = ref.watch(demoModeProvider);
    final persistent = ref.watch(usesPersistentAuthProvider);
    return PageBody(
      title: 'Make yourself at home.',
      subtitle: 'Your preferences and demo controls.',
      children: [
        Panel(
          child: Row(
            children: [
              const CircleAvatar(radius: 26, child: Icon(Icons.person_outline)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.displayName ?? '',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(user?.email ?? ''),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionTitle('Preferences'),
        Panel(
          child: Column(
            children: [
              const _ReminderSwitch(),
              const Divider(),
              const ExplanationConsent(),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionTitle('Classroom demo'),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Preview each data state without changing the sample records. Offline mode keeps records readable and blocks loan changes.',
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<DemoMode>(
                key: ValueKey(mode),
                isExpanded: true,
                itemHeight: null,
                initialValue: mode,
                decoration: const InputDecoration(labelText: 'Demo data state'),
                items: [
                  for (final option in DemoMode.values)
                    DropdownMenuItem(value: option, child: Text(option.name)),
                ],
                onChanged: (v) {
                  if (v != null) ref.read(demoModeProvider.notifier).setMode(v);
                },
              ),
              const SizedBox(height: 20),
              const Text(
                'To demonstrate both sides of an agreement, sign out and choose the other demo account. Abel and Sara share the sample loan; Sara owns the first two offers.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionTitle('Privacy'),
        if (persistent)
          const Panel(
            child: Text(
              'This classroom build uses Firebase Auth for account access and Firestore for lending records. Loan history is cached on this device. Optional private receipt notes and Android camera photos stay on this device, not in Firestore or AI requests. Signing out clears the account loan cache and private receipts and cancels reminders. No money moves.',
            ),
          )
        else
          const Panel(
            child: Text(
              'Reminder and AI preferences are saved on this device for each account. Demo records are held in memory. No money moves. Private receipt evidence is not uploaded.',
            ),
          ),
        const SizedBox(height: 24),
        const _SignOutButton(),
      ],
    );
  }
}

// Generated with OpenAI Codex; student review and individual explanation pending.
class _ReminderSwitch extends ConsumerStatefulWidget {
  const _ReminderSwitch();

  @override
  ConsumerState<_ReminderSwitch> createState() => _ReminderSwitchState();
}

class _ReminderSwitchState extends ConsumerState<_ReminderSwitch> {
  bool _pending = false;

  Future<void> _change(bool enabled) async {
    final uid = ref.read(authProvider)?.id;
    if (uid == null || _pending) return;
    setState(() => _pending = true);
    try {
      if (enabled) {
        await ref.read(reminderCoordinatorProvider).requestPermission();
      }
      if (!mounted || ref.read(authProvider)?.id != uid) return;
      await savePreferences(context, ref, reminders: enabled);
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(preferencesProvider.select((p) => p.reminders));
    final status = ref.watch(reminderStatusProvider).value;
    final message = !enabled
        ? 'Off. Due dates remain visible in your loan schedule.'
        : switch (status) {
            ReminderStatus.scheduled =>
              'Android reminders are enabled for unpaid due dates.',
            ReminderStatus.denied => 'Notifications are blocked. Check Android notification settings or turn reminders off and on to retry. Due dates remain visible in your loans.',
            ReminderStatus.unavailable => 'Device reminders are unavailable here. Check due dates in your loans.',
            _ => 'Waiting for the current loan schedule. Due dates remain visible in your loans.',
          };
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Repayment reminders'),
      subtitle: Text(message),
      value: enabled,
      onChanged: _pending ? null : _change,
    );
  }
}

class _SignOutButton extends ConsumerStatefulWidget {
  const _SignOutButton();

  @override
  ConsumerState<_SignOutButton> createState() => _SignOutButtonState();
}

class _SignOutButtonState extends ConsumerState<_SignOutButton> {
  bool _pending = false;

  Future<void> _signOut() async {
    if (_pending) return;
    setState(() => _pending = true);
    try {
      ref.read(demoModeProvider.notifier).setMode(DemoMode.normal);
      await ref.read(authProvider.notifier).signOut();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not sign out. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: _pending ? null : _signOut,
    icon: const Icon(Icons.logout),
    label: const Text('Sign out'),
  );
}
