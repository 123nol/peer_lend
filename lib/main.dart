import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'core/data/authenticated_api.dart';
import 'core/data/firestore_lending_reads.dart';
import 'core/providers/lending_providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/data/firebase_auth_repository.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/loans/data/local/loan_cache_providers.dart';
import 'features/loans/data/local/open_loan_cache.dart';
import 'features/settings/data/local_preferences_repository.dart';
import 'features/settings/presentation/preferences_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const projectId = 'demo-peer-lend';
  final host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? '10.0.2.2'
      : '127.0.0.1';
  final app = await Firebase.initializeApp(demoProjectId: projectId);
  final auth = FirebaseAuth.instanceFor(app: app);
  final firestore = FirebaseFirestore.instanceFor(app: app);
  firestore.settings = const Settings(persistenceEnabled: false);
  const authHost = String.fromEnvironment('FIREBASE_AUTH_HOST');
  const authPort = int.fromEnvironment(
    'FIREBASE_AUTH_PORT',
    defaultValue: 9099,
  );
  const firestoreHost = String.fromEnvironment('FIRESTORE_HOST');
  const firestorePort = int.fromEnvironment(
    'FIRESTORE_PORT',
    defaultValue: 8080,
  );
  await auth.useAuthEmulator(authHost.isEmpty ? host : authHost, authPort);
  firestore.useFirestoreEmulator(
    firestoreHost.isEmpty ? host : firestoreHost,
    firestorePort,
  );

  const apiUrl = String.fromEnvironment('PEERLEND_API_URL');
  await runPeerLend(
    auth: auth,
    firestore: firestore,
    baseUri: Uri.parse(apiUrl.isEmpty ? 'http://$host:8081' : apiUrl),
    loanCacheName: 'peer_lend_loans',
  );
}

Future<void> runPeerLend({
  required FirebaseAuth auth,
  required FirebaseFirestore firestore,
  required Uri baseUri,
  required String loanCacheName,
}) async {
  final repository = FirebaseAuthRepository(auth);
  final reads = FirestoreLendingReads(firestore);
  final storage = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        remoteLendingReadsProvider.overrideWithValue(reads),
        peerLendApiUriProvider.overrideWithValue(baseUri),
        authenticatedApiProvider.overrideWith((ref) {
          final client = http.Client();
          ref.onDispose(client.close);
          return AuthenticatedApi(
            client,
            ref.watch(peerLendApiUriProvider),
            repository.idToken,
          );
        }),
        driftLoanCacheProvider.overrideWith((ref) {
          final cache = openPersistentLoanCache(loanCacheName);
          ref.onDispose(cache.close);
          return cache;
        }),
        fetchLoanSnapshotsProvider.overrideWithValue(reads.fetchLoans),
        loanRefreshIntervalProvider.overrideWithValue(
          const Duration(seconds: 15),
        ),
        preferencesRepositoryProvider.overrideWithValue(
          LocalPreferencesRepository(
            storage,
            namespace: auth.app.options.projectId,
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
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(authProvider.select((user) => user?.id), (previous, uid) {
      if (uid != null && previous != uid) {
        ref.read(loanCacheSessionsProvider).open(uid);
      }
    });
    return MaterialApp.router(
      title: 'PeerLend',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
