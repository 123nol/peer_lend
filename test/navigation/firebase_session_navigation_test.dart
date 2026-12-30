import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/core/router/app_router.dart';
import 'package:peer_lend/features/auth/domain/app_user.dart';
import 'package:peer_lend/features/auth/domain/auth_repository.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/main.dart';

const _borrower = AppUser(
  id: 'borrower',
  displayName: 'Abel',
  email: 'abel@demo.test',
);

class _SessionRepository implements PersistentAuthRepository {
  final _sessions = StreamController<AppUser?>.broadcast();
  final calls = <String>[];
  int watches = 0;
  AppUser? _currentUser;

  void emit(AppUser? user) {
    _currentUser = user;
    _sessions.add(user);
  }

  void emitFailure() => _sessions.addError(StateError('Session unavailable'));

  @override
  Stream<AppUser?> watchSession() {
    watches++;
    return _sessions.stream;
  }

  @override
  Future<String?> idToken() async =>
      _currentUser == null ? null : 'fixture-token';

  @override
  Future<AppUser> signIn(String email, String password) async {
    emit(_borrower);
    return _borrower;
  }

  @override
  Future<AppUser> register(String name, String email, String password) =>
      signIn(email, password);

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    emit(null);
  }

  Future<void> close() => _sessions.close();
}

void main() {
  testWidgets('waits for a restored session, then opens the protected link', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _SessionRepository();
    addTearDown(repository.close);
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PeerLendApp(),
      ),
    );
    final router = container.read(routerProvider);
    router.go('/loans/loan-demo?source=restored');
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Welcome back'), findsNothing);
    expect(find.text('Every step, in view.'), findsNothing);

    repository.emit(_borrower);
    await tester.pumpAndSettle();
    expect(find.text('Every step, in view.'), findsOneWidget);
    expect(
      router.routeInformationProvider.value.uri.toString(),
      '/loans/loan-demo?source=restored',
    );
    expect(await container.read(authIdTokenProvider)(), 'fixture-token');
  });

  testWidgets('session restore failure keeps the protected link and retries', (
    tester,
  ) async {
    final repository = _SessionRepository();
    addTearDown(repository.close);
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PeerLendApp(),
      ),
    );
    final router = container.read(routerProvider);
    router.go('/loans/loan-demo?source=retry');
    await tester.pump();
    repository.emitFailure();
    await tester.pumpAndSettle();
    expect(find.text('Could not restore your session.'), findsOneWidget);
    expect(find.text('Every step, in view.'), findsNothing);
    final priorWatches = repository.watches;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();
    expect(repository.watches, greaterThan(priorWatches));
    repository.emit(_borrower);
    await tester.pumpAndSettle();
    expect(find.text('Every step, in view.'), findsOneWidget);
    expect(
      router.routeInformationProvider.value.uri.toString(),
      '/loans/loan-demo?source=retry',
    );
  });

  testWidgets('anonymous session signs in at the link and clears on sign-out', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _SessionRepository();
    addTearDown(repository.close);
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        clearAccountCacheProvider.overrideWithValue(
          (uid) async => repository.calls.add('clear:$uid'),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PeerLendApp(),
      ),
    );
    container.read(routerProvider).go('/loans/loan-demo');
    await tester.pump();
    repository.emit(null);
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Continue as Abel'), findsNothing);

    final auth = container.read(authProvider.notifier);
    await auth.signIn(_borrower.email, 'demopass123');
    await tester.pumpAndSettle();
    expect(find.text('Every step, in view.'), findsOneWidget);

    await auth.signOut();
    await tester.pumpAndSettle();
    expect(repository.calls, ['clear:borrower', 'signOut']);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Every step, in view.'), findsNothing);
    expect(await container.read(authIdTokenProvider)(), isNull);
  });
}
