import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../loans/data/local/loan_cache_providers.dart';
import '../../reminders/data/device_reminder_service.dart';
import '../../repayments/presentation/private_receipt_providers.dart';
import '../data/in_memory_auth_repository.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => InMemoryAuthRepository(),
);

final usesPersistentAuthProvider = Provider<bool>(
  (ref) => ref.watch(authRepositoryProvider) is PersistentAuthRepository,
);

final persistentSessionProvider = StreamProvider<AppUser?>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return repository is PersistentAuthRepository
      ? repository.watchSession()
      : Stream<AppUser?>.value(null);
});

typedef ClearAccountCache = Future<void> Function(String uid);

// AI-assisted reminder cancellation; student review pending.
/// Clears device reminders, private receipts and cached loans for the account.
final clearAccountCacheProvider = Provider<ClearAccountCache>((ref) {
  final reminders = ref.watch(reminderCoordinatorProvider);
  final receipts = ref.watch(receiptVaultProvider);
  final loans = ref.watch(loanCacheSessionsProvider);
  return (uid) async {
    await reminders.clearForSignOut(uid);
    await receipts.close(uid);
    await loans.close(uid);
  };
});

final authIdTokenProvider = Provider<Future<String?> Function()>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return repository is PersistentAuthRepository
      ? repository.idToken
      : () async => null;
});

final authProvider = NotifierProvider<AuthController, AppUser?>(
  AuthController.new,
);

class AuthController extends Notifier<AppUser?> {
  @override
  AppUser? build() {
    if (!ref.watch(usesPersistentAuthProvider)) return null;
    final session = ref.watch(persistentSessionProvider);
    return session.hasError ? null : session.value;
  }

  FutureOr<void> signIn(String email, String password) =>
      _authenticate((repository) => repository.signIn(email, password));

  FutureOr<void> register(String name, String email, String password) =>
      _authenticate((repository) => repository.register(name, email, password));

  FutureOr<void> _authenticate(
    FutureOr<AppUser> Function(AuthRepository) action,
  ) {
    final repository = ref.read(authRepositoryProvider);
    final result = action(repository);
    if (repository is PersistentAuthRepository) {
      // The SDK stream is the authority for both sign-in and session restore.
      return Future<AppUser>.value(result).then<void>((_) {});
    }
    if (result is Future<AppUser>) {
      return result.then<void>((user) {
        if (ref.mounted) state = user;
      });
    }
    state = result;
  }

  FutureOr<void> signOut() {
    final repository = ref.read(authRepositoryProvider);
    final user = state;
    final cleanup = ref.read(clearAccountCacheProvider);
    if (repository is PersistentAuthRepository) {
      return _signOutPersistent(repository, user, cleanup);
    }
    state = null;
    if (user != null) return cleanup(user.id);
  }

  Future<void> _signOutPersistent(
    PersistentAuthRepository repository,
    AppUser? user,
    ClearAccountCache cleanup,
  ) async {
    if (user != null) await cleanup(user.id);
    await repository.signOut();
  }
}
