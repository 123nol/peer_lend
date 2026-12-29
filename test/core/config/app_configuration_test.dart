import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/core/config/app_configuration.dart';

void main() {
  const sender = '123456789';
  const androidApp = '1:$sender:android:abcdef123456';

  AppConfiguration production({
    String api = AppConfiguration.productionApi,
    String project = AppConfiguration.productionProject,
    String key = 'test-client-key',
    String app = androidApp,
    String senderId = sender,
    bool isAndroid = true,
  }) => AppConfiguration.resolve(
    flavor: 'production',
    isAndroid: isAndroid,
    apiUrl: api,
    firebaseProject: project,
    firebaseApiKey: key,
    firebaseAppId: app,
    firebaseSenderId: senderId,
  );

  test('development Android uses only emulator options', () {
    final config = AppConfiguration.resolve(
      flavor: 'development',
      isAndroid: true,
      firebaseProject: AppConfiguration.productionProject,
      firebaseApiKey: 'unused',
      firebaseAppId: androidApp,
      firebaseSenderId: sender,
    );
    expect(config.usesEmulators, isTrue);
    expect(config.projectId, 'demo-peer-lend');
    expect(config.apiUri.toString(), 'http://10.0.2.2:8081');
  });

  test('web stays on emulator by default', () {
    final config = AppConfiguration.resolve(flavor: null, isAndroid: false);
    expect(config.usesEmulators, isTrue);
    expect(config.apiUri.toString(), 'http://127.0.0.1:8081');
  });

  test('production uses registered Android Firebase and exact HTTPS API', () {
    final config = production();
    expect(config.usesEmulators, isFalse);
    expect(config.projectId, 'peerlend-project');
    expect(config.firebaseOptions?.appId, androidApp);
    expect(config.apiUri.toString(), AppConfiguration.productionApi);
  });

  test('production never accepts insecure or unrelated endpoints', () {
    for (final api in [
      'http://peerlend-api.onrender.com',
      'https://example.com',
      'https://peerlend-api.onrender.com/health',
      'https://peerlend-api.onrender.com:444',
      'https://peerlend-api.onrender.com?token=1',
    ]) {
      expect(() => production(api: api), throwsFormatException);
    }
  });

  test('production refuses missing or mismatched client registration', () {
    expect(() => production(project: 'demo-peer-lend'), throwsFormatException);
    expect(() => production(key: ''), throwsFormatException);
    expect(
      () => production(app: '1:$sender:web:abcdef'),
      throwsFormatException,
    );
    expect(() => production(senderId: '9876'), throwsFormatException);
    expect(() => production(isAndroid: false), throwsFormatException);
    expect(
      () => AppConfiguration.resolve(flavor: null, isAndroid: true),
      throwsFormatException,
    );
  });
}
