// Drafted with ChatGPT. Student review and verification required before submission.
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/features/settings/data/local_preferences_repository.dart';
import 'package:peer_lend/features/settings/domain/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a new adapter loads only the requested account preferences', () async {
    SharedPreferences.setMockInitialValues({});
    final initial = LocalPreferencesRepository(
      await SharedPreferences.getInstance(),
    );
    await initial.save('borrower', const Preferences(reminders: true));
    await initial.save('lender', const Preferences(aiConsent: true));

    final storage = await SharedPreferences.getInstance();
    await storage.reload();
    final reopened = LocalPreferencesRepository(storage);
    expect(reopened.get('borrower'), const Preferences(reminders: true));
    expect(reopened.get('lender'), const Preferences(aiConsent: true));
    expect(reopened.get('unknown'), const Preferences());
    await reopened.save('lender', const Preferences());
    await storage.reload();
    expect(reopened.get('lender').aiConsent, isFalse);
  });
}
