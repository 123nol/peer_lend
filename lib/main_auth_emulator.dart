import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/auth/data/firebase_auth_repository.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'main.dart' show PeerLendApp;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const projectId = 'demo-peer-lend';
  const configuredHost = String.fromEnvironment('FIREBASE_AUTH_HOST');
  const port = int.fromEnvironment('FIREBASE_AUTH_PORT', defaultValue: 9099);
  final host = configuredHost.isNotEmpty
      ? configuredHost
      : !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? '10.0.2.2'
      : '127.0.0.1';

  try {
    final app = await Firebase.initializeApp(demoProjectId: projectId);
    final auth = FirebaseAuth.instanceFor(app: app);
    await auth.useAuthEmulator(host, port);
    runApp(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FirebaseAuthRepository(auth),
          ),
        ],
        child: const PeerLendApp(),
      ),
    );
  } on Object {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text('Could not start the PeerLend Auth emulator app.'),
          ),
        ),
      ),
    );
  }
}
