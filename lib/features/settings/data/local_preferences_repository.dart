import 'package:shared_preferences/shared_preferences.dart';

import '../domain/preferences.dart';
import 'in_memory_preferences_repository.dart';

class LocalPreferencesRepository implements PreferencesRepository {
  LocalPreferencesRepository(
    this.storage, {
    this.isDurableAccount,
    this.namespace = 'demo',
  });

  final SharedPreferences storage;
  final String namespace;
  final bool Function(String uid)? isDurableAccount;
  final _temporary = InMemoryPreferencesRepository();

  // Bit 2 was permission for a local simulation only. Ask again before
  // sharing fictional terms with an external provider.
  static const _providerConsent = 4;

  bool _canPersist(String uid) => isDurableAccount?.call(uid) ?? true;

  String _key(String uid) =>
      'peer_lend.preferences.v1.${Uri.encodeComponent(namespace)}.${Uri.encodeComponent(uid)}';

  @override
  Preferences get(String userId) {
    if (!_canPersist(userId)) return _temporary.get(userId);
    final raw = storage.get(_key(userId));
    final flags = raw is int ? raw : 0;
    return Preferences(
      reminders: (flags & 1) != 0,
      aiConsent: (flags & _providerConsent) != 0,
    );
  }

  @override
  Future<void> save(String userId, Preferences preferences) async {
    if (!_canPersist(userId)) return _temporary.save(userId, preferences);
    final flags =
        (preferences.reminders ? 1 : 0) |
        (preferences.aiConsent ? _providerConsent : 0);
    if (!await storage.setInt(_key(userId), flags)) {
      throw StateError('Could not save local preferences.');
    }
  }
}
