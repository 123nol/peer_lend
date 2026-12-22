import 'dart:async';

import 'app_user.dart';

abstract interface class AuthRepository {
  FutureOr<AppUser> signIn(String email, String password);
  FutureOr<AppUser> register(String name, String email, String password);
}

abstract interface class PersistentAuthRepository implements AuthRepository {
  Stream<AppUser?> watchSession();
  Future<String?> idToken();
  Future<void> signOut();
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}
