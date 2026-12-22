import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

class FirebaseAuthRepository implements PersistentAuthRepository {
  FirebaseAuthRepository(this._auth);

  final FirebaseAuth _auth;
  Completer<void>? _registration;

  AppUser _toAppUser(User user) {
    final email = user.email ?? '';
    final name = user.displayName?.trim();
    return AppUser(
      id: user.uid,
      displayName: name != null && name.isNotEmpty ? name : email,
      email: email,
    );
  }

  @override
  Stream<AppUser?> watchSession() async* {
    await for (final event in _auth.userChanges()) {
      // Firebase signs a new account in before its profile update completes.
      if (event != null) await _registration?.future;
      final current = _auth.currentUser;
      if (event?.uid != current?.uid) continue;
      yield current == null ? null : _toAppUser(current);
    }
  }

  @override
  Future<AppUser> signIn(String email, String password) => _run(() async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _toAppUser(credential.user!);
  });

  @override
  Future<AppUser> register(String name, String email, String password) =>
      _run(() async {
        final displayName = name.trim();
        if (displayName.isEmpty) {
          throw const AuthFailure('Enter your name.');
        }
        if (_registration != null) {
          throw const AuthFailure('An account is already being created.');
        }
        final registration = _registration = Completer<void>();
        try {
          final credential = await _auth.createUserWithEmailAndPassword(
            email: email.trim(),
            password: password,
          );
          final user = credential.user!;
          try {
            await user.updateDisplayName(displayName);
          } on FirebaseAuthException {
            await _auth.signOut();
            throw const AuthFailure(
              'Your account was created, but the name was not saved. Sign in to continue.',
            );
          }
          return _toAppUser(_auth.currentUser ?? user);
        } finally {
          _registration = null;
          registration.complete();
        }
      });

  @override
  Future<String?> idToken() async {
    final user = _auth.currentUser;
    final token = await user?.getIdToken();
    return _auth.currentUser?.uid == user?.uid ? token : null;
  }

  @override
  Future<void> signOut() => _run(_auth.signOut);

  Future<T> _run<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(switch (error.code) {
        'invalid-credential' ||
        'user-not-found' ||
        'wrong-password' => 'Email or password is incorrect.',
        'email-already-in-use' => 'That email is already registered.',
        'invalid-email' => 'Enter a valid email address.',
        'weak-password' => 'Choose a stronger password.',
        'network-request-failed' => 'Check your connection and try again.',
        'too-many-requests' => 'Too many attempts. Try again later.',
        _ => 'Authentication could not be completed. Try again.',
      });
    }
  }
}
