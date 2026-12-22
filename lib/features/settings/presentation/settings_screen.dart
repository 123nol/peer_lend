import '../../../core/providers/demo_mode.dart';
import '../../../core/widgets/ui.dart';
import '../../auth/presentation/auth_controller.dart';
import 'preferences_controller.dart';
import 'save_preferences.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider);
    final preferences = ref.watch(preferencesProvider);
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
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Repayment reminders'),
                subtitle: const Text(
                  'Demo preference only. Device notifications are not scheduled yet.',
                ),
                value: preferences.reminders,
                onChanged: (v) => savePreferences(context, ref, reminders: v),
              ),
              const Divider(),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Example explanations'),
                subtitle: const Text(
                  'Allow the local explanation preview for fictional terms.',
                ),
                value: preferences.aiConsent,
                onChanged: (v) => savePreferences(context, ref, aiConsent: v),
              ),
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
              'This classroom build uses Firebase Auth for account access and Firestore for lending records. Loan history is cached on this device. Signing out clears your loan cache. No money moves and no photo is stored.',
            ),
          )
        else
          const Panel(
            child: Text(
              'Reminder and example-explanation preferences are saved on this device for each account. Demo records are held in memory. No money moves and no receipt photo is saved.',
            ),
          ),
        const SizedBox(height: 24),
        const _SignOutButton(),
      ],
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
