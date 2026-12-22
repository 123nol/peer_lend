import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'main.dart' show runPeerLend;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const projectId = 'peerlend-project';
  const configuredProjectId = String.fromEnvironment('projectId');
  const apiKey = String.fromEnvironment('apiKey');
  const appId = String.fromEnvironment('appId');
  const messagingSenderId = String.fromEnvironment('messagingSenderId');
  const authDomain = String.fromEnvironment('authDomain');
  if (!kIsWeb ||
      configuredProjectId != projectId ||
      [
        apiKey,
        appId,
        messagingSenderId,
        authDomain,
      ].any((value) => value.isEmpty)) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Start the Chrome cloud demo with the peerlend-project web '
              'configuration described in README.md.',
            ),
          ),
        ),
      ),
    );
    return;
  }

  final app = await Firebase.initializeApp(
    options: const FirebaseOptions(
      projectId: projectId,
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: messagingSenderId,
      authDomain: authDomain,
    ),
  );
  final firestore = FirebaseFirestore.instanceFor(app: app);
  firestore.settings = const Settings(persistenceEnabled: false);

  const apiUrl = String.fromEnvironment(
    'PEERLEND_API_URL',
    defaultValue: 'http://127.0.0.1:8081',
  );
  await runPeerLend(
    auth: FirebaseAuth.instanceFor(app: app),
    firestore: firestore,
    baseUri: Uri.parse(apiUrl),
    loanCacheName: 'peer_lend_loans_$projectId',
  );
}
