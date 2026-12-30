import 'package:firebase_core/firebase_core.dart';

/// The native build flavour selects the backend. Web and desktop retain the
/// development setup, and production never falls back to emulators.
class AppConfiguration {
  const AppConfiguration._({
    required this.projectId,
    required this.apiUri,
    required this.emulatorHost,
    required this.firebaseOptions,
  });

  static const developmentProject = 'demo-peer-lend';
  static const productionProject = 'peerlend-project';
  static const productionApi = 'https://peerlend-api.onrender.com';

  final String projectId;
  final Uri apiUri;
  final String emulatorHost;
  final FirebaseOptions? firebaseOptions;
  bool get usesEmulators => firebaseOptions == null;

  factory AppConfiguration.resolve({
    required String? flavor,
    required bool isAndroid,
    String apiUrl = const String.fromEnvironment('PEERLEND_API_URL'),
    String firebaseProject = const String.fromEnvironment(
      'PEERLEND_FIREBASE_PROJECT_ID',
    ),
    String firebaseApiKey = const String.fromEnvironment(
      'PEERLEND_FIREBASE_API_KEY',
    ),
    String firebaseAppId = const String.fromEnvironment(
      'PEERLEND_FIREBASE_APP_ID',
    ),
    String firebaseSenderId = const String.fromEnvironment(
      'PEERLEND_FIREBASE_SENDER_ID',
    ),
  }) {
    final host = isAndroid ? '10.0.2.2' : '127.0.0.1';
    if (flavor == 'development' || (flavor == null && !isAndroid)) {
      return AppConfiguration._(
        projectId: developmentProject,
        apiUri: Uri.parse(apiUrl.isEmpty ? 'http://$host:8081' : apiUrl),
        emulatorHost: host,
        firebaseOptions: null,
      );
    }
    if (flavor != 'production' || !isAndroid) {
      throw const FormatException(
        'Select the Android development or production flavour.',
      );
    }
    final uri = Uri.tryParse(apiUrl.isEmpty ? productionApi : apiUrl);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != Uri.parse(productionApi).host ||
        uri.port != 443 ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      throw const FormatException(
        'Use the team production HTTPS API endpoint.',
      );
    }
    if (firebaseProject != productionProject ||
        firebaseApiKey.trim().isEmpty ||
        !RegExp(r'^\d+$').hasMatch(firebaseSenderId) ||
        !RegExp('^1:$firebaseSenderId:android:[a-fA-F0-9]+\$')
            .hasMatch(firebaseAppId)) {
      throw const FormatException(
        'Production requires the registered Android Firebase client configuration.',
      );
    }
    return AppConfiguration._(
      projectId: productionProject,
      apiUri: uri,
      emulatorHost: host,
      firebaseOptions: FirebaseOptions(
        apiKey: firebaseApiKey,
        appId: firebaseAppId,
        messagingSenderId: firebaseSenderId,
        projectId: productionProject,
      ),
    );
  }
}
