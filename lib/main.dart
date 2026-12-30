import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'core/config/app_configuration.dart';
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
import 'features/repayments/data/receipts/receipt_platform.dart';
import 'features/repayments/presentation/private_receipt_providers.dart';
import 'features/settings/presentation/preferences_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  final AppConfiguration config;
  try {
    config = AppConfiguration.resolve(flavor: appFlavor, isAndroid: isAndroid);
  } on FormatException catch (error) {
    runApp(
      MaterialApp(
        home: Scaffold(body: Center(child: Text(error.message))),
      ),
    );
    return;
  }
  final FirebaseApp app;
  try {
    app = await (config.usesEmulators
        ? Firebase.initializeApp(demoProjectId: config.projectId)
        : Firebase.initializeApp(options: config.firebaseOptions));
  } on FirebaseException {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Could not initialize Firebase. Check the app configuration and restart.',
            ),
          ),
        ),
      ),
    );
    return;
  }
  final auth = FirebaseAuth.instanceFor(app: app);
  final firestore = FirebaseFirestore.instanceFor(app: app);
  firestore.settings = const Settings(persistenceEnabled: false);
  if (config.usesEmulators) {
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
    await auth.useAuthEmulator(
      authHost.isEmpty ? config.emulatorHost : authHost,
      authPort,
    );
    firestore.useFirestoreEmulator(
      firestoreHost.isEmpty ? config.emulatorHost : firestoreHost,
      firestorePort,
    );
  }

  await discardLostCameraData(isAndroid: isAndroid);
  final repository = FirebaseAuthRepository(auth);
  final reads = FirestoreLendingReads(firestore);
  final storage = await SharedPreferences.getInstance();
  final baseUri = config.apiUri;
  runApp(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        receiptStoreProvider.overrideWithValue(
          createReceiptStore(isAndroid: isAndroid),
        ),
        receiptCameraProvider.overrideWithValue(
          createReceiptCamera(isAndroid: isAndroid),
        ),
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
          final cache = openPersistentLoanCache();
          ref.onDispose(cache.close);
          return cache;
        }),
        fetchLoanSnapshotsProvider.overrideWithValue(reads.fetchLoans),
        loanRefreshIntervalProvider.overrideWithValue(
          const Duration(seconds: 15),
        ),
        preferencesRepositoryProvider.overrideWithValue(
          LocalPreferencesRepository(storage, namespace: config.projectId),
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
    ref.watch(receiptSessionLifecycleProvider);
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
