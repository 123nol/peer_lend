import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/features/auth/data/firebase_auth_repository.dart';
import 'package:peer_lend/features/auth/domain/app_user.dart';
import 'package:peer_lend/features/auth/domain/auth_repository.dart';

void main() {
  group('FirebaseAuthRepository', () {
    late _FirebaseAuth auth;
    late FirebaseAuthRepository repository;

    setUp(() {
      auth = _FirebaseAuth();
      repository = FirebaseAuthRepository(auth);
      addTearDown(auth.changes.close);
    });

    test(
      'maps sign-in and uses the email when the display name is blank',
      () async {
        auth.account.displayName = '   ';

        final user = await repository.signIn(
          ' borrower@example.test ',
          'fixture',
        );

        expect(auth.receivedEmail, 'borrower@example.test');
        expect(
          user,
          const AppUser(
            id: 'borrower',
            displayName: 'borrower@example.test',
            email: 'borrower@example.test',
          ),
        );
      },
    );

    test('waits for the registration profile before emitting the session', () async {
      final saveProfile = Completer<void>();
      auth.account.pendingProfileUpdate = saveProfile.future;
      const borrower = AppUser(
        id: 'borrower',
        displayName: 'Abel',
        email: 'borrower@example.test',
      );
      final sessions = StreamIterator(repository.watchSession());
      addTearDown(sessions.cancel);
      final signedIn = sessions.moveNext();
      await Future<void>.delayed(Duration.zero);

      final registration = repository.register(
        ' Abel ',
        ' borrower@example.test ',
        'fixture',
      );
      // Let the sign-in event reach the repository while the SDK update waits.
      await Future<void>.delayed(Duration.zero);
      saveProfile.complete();

      expect(await registration, borrower);
      expect(auth.receivedEmail, 'borrower@example.test');
      expect(await signedIn, isTrue);
      expect(sessions.current, borrower);

      final signedOut = sessions.moveNext();
      await repository.signOut();
      expect(await signedOut, isTrue);
      expect(sessions.current, isNull);
    });

    test('maps invalid Firebase credentials to AuthFailure', () async {
      auth.signInError = FirebaseAuthException(code: 'invalid-credential');

      await expectLater(
        repository.signIn('borrower@example.test', 'fixture'),
        throwsA(
          isA<AuthFailure>().having(
            (failure) => failure.message,
            'message',
            'Email or password is incorrect.',
          ),
        ),
      );
    });

    test('discards an ID token if the user signs out while it loads', () async {
      await repository.signIn('borrower@example.test', 'fixture');
      expect(await repository.idToken(), 'fixture-id-token');

      final token = Completer<String?>();
      auth.account.pendingToken = token.future;
      final pending = repository.idToken();
      await repository.signOut();
      token.complete('old-fixture-id-token');

      expect(await pending, isNull);
    });
  });
}

class _FirebaseAuth extends Fake implements FirebaseAuth {
  final changes = StreamController<User?>.broadcast();
  final account = _FirebaseUser();
  FirebaseAuthException? signInError;
  String? receivedEmail;

  @override
  User? currentUser;

  @override
  Stream<User?> userChanges() => changes.stream;

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (signInError case final error?) throw error;
    return _authenticate(email);
  }

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async => _authenticate(email);

  UserCredential _authenticate(String email) {
    receivedEmail = email;
    currentUser = account;
    changes.add(currentUser);
    return _UserCredential(account);
  }

  @override
  Future<void> signOut() async {
    currentUser = null;
    changes.add(null);
  }
}

class _FirebaseUser extends Fake implements User {
  Future<void>? pendingProfileUpdate;
  Future<String?>? pendingToken;

  @override
  String get uid => 'borrower';

  @override
  String get email => 'borrower@example.test';

  @override
  String? displayName;

  @override
  Future<void> updateDisplayName(String? displayName) async {
    await pendingProfileUpdate;
    this.displayName = displayName;
  }

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async {
    if (pendingToken case final token?) return token;
    return 'fixture-id-token';
  }
}

class _UserCredential extends Fake implements UserCredential {
  _UserCredential(this.user);

  @override
  final User user;
}
