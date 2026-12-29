import '../../../core/widgets/ui.dart';
import '../../settings/presentation/preferences_controller.dart';
import '../../settings/presentation/save_preferences.dart';

class ExplanationConsent extends ConsumerWidget {
  const ExplanationConsent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: const Text('Allow AI explanations'),
    subtitle: const Text(
      'When you open an explanation, PeerLend may share the fictional '
      'amount, annual rate, duration and calculated schedule with an AI provider. '
      'This choice is saved for this account on this device. '
      'Turn it off here or in Settings to stop future requests.',
    ),
    value: ref.watch(preferencesProvider).aiConsent,
    onChanged: (value) => savePreferences(context, ref, aiConsent: value),
  );
}
