import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

import 'features/settings/data/local_preferences_repository.dart';
import 'features/settings/presentation/preferences_controller.dart';

// Drafted with ChatGPT. Student review and verification required.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        preferencesRepositoryProvider.overrideWithValue(
          LocalPreferencesRepository(
            storage,
            // Generated in-memory accounts reuse their IDs on app restart.
            isDurableAccount: (uid) => !uid.startsWith('user-'),
          ),
        ),
      ],
      child: const PeerLendApp(),
    ),
  );
}

class PeerLendApp extends ConsumerWidget {
  const PeerLendApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'PeerLend',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    routerConfig: ref.watch(routerProvider),
  );
}
