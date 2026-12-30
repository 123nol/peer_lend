import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/features/settings/presentation/settings_screen.dart';

void main() {
  testWidgets('Firebase settings accurately disclose local receipt storage', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [usesPersistentAuthProvider.overrideWithValue(true)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: SettingsScreen())),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Android camera photos stay on this device'),
      findsOneWidget,
    );
    expect(
      find.textContaining('not in Firestore or AI requests'),
      findsOneWidget,
    );
    expect(find.textContaining('no photo is stored'), findsNothing);
  });
}
