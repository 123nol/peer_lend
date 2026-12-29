import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peer_lend/core/data/authenticated_api.dart';
import 'package:peer_lend/core/providers/demo_mode.dart';
import 'package:peer_lend/core/providers/lending_providers.dart';
import 'package:peer_lend/core/router/app_router.dart';
import 'package:peer_lend/features/auth/presentation/auth_controller.dart';
import 'package:peer_lend/features/explanations/data/http_explanation_service.dart';
import 'package:peer_lend/features/offers/domain/offer.dart';
import 'package:peer_lend/features/settings/data/local_preferences_repository.dart';
import 'package:peer_lend/features/settings/presentation/preferences_controller.dart';
import 'package:peer_lend/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _terms = LoanTerms(
  principalMinor: 100000,
  annualRateBps: 1200,
  termMonths: 3,
);
const _prose =
    'Simple interest uses the original amount. The final payment includes rounding.';
final _base = Uri.parse('https://peer.example.test/api/');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('old simulation opt-in does not grant provider consent', () async {
    SharedPreferences.setMockInitialValues({
      'peer_lend.preferences.v1.demo.user': 3,
    });
    final storage = await SharedPreferences.getInstance();
    final prefs = LocalPreferencesRepository(storage).get('user');
    expect(prefs.reminders, isTrue);
    expect(prefs.aiConsent, isFalse);
  });

  test(
    'withdrawal before or during token refresh prevents sending terms',
    () async {
      var consent = false;
      var tokenLoads = 0;
      final client = MockClient((_) async => fail('Unexpected HTTP request'));
      addTearDown(client.close);
      final service = HttpExplanationService(
        AuthenticatedApi(client, _base, () async {
          tokenLoads++;
          consent = false;
          return 'fictional-token';
        }),
      );
      for (final enabled in [false, true]) {
        consent = enabled;
        await expectLater(
          service.explain(_terms, hasConsent: () => consent),
          throwsA(isA<ApiFailure>()),
        );
      }
      expect(tokenLoads, 1);
    },
  );

  test(
    'rejects provider failures, malformed output, amounts and timeouts',
    () async {
      final replies = [
        http.Response('provider details', 503),
        http.Response('{"source":"ai","explanation":false}', 200),
        http.Response('{"explanation":"Missing attribution."}', 200),
        http.Response('{"source":"ai","explanation":"Pay 900 ETB."}', 200),
      ];
      final client = MockClient((_) async {
        if (replies.isNotEmpty) return replies.removeAt(0);
        return Completer<http.Response>().future;
      });
      addTearDown(client.close);
      final service = HttpExplanationService(
        AuthenticatedApi(
          client,
          _base,
          () async => 'fictional-token',
          timeout: const Duration(milliseconds: 100),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await expectLater(
          service.explain(_terms, hasConsent: () => true),
          throwsA(isA<ApiFailure>()),
        );
      }
      expect(replies, isEmpty);
    },
  );

  testWidgets(
    'consent gates requests, AI attribution, retry and local fallback',
    (tester) async {
      final requests = <http.Request>[];
      final reply = Completer<http.Response>();
      final client = MockClient((request) async {
        requests.add(request);
        if (requests.length == 1) return reply.future;
        return http.Response('{"error":"explanation_unavailable"}', 503);
      });
      addTearDown(client.close);
      final app = ProviderContainer(
        overrides: [
          authenticatedApiProvider.overrideWithValue(
            AuthenticatedApi(client, _base, () async => 'fictional-token'),
          ),
        ],
      );
      addTearDown(app.dispose);
      app.read(authProvider.notifier).signIn('abel@demo.test', 'demo1234');
      await tester.pumpWidget(
        UncontrolledProviderScope(container: app, child: const PeerLendApp()),
      );
      await tester.pumpAndSettle();
      app.read(routerProvider).go('/offers/offer-1/explanation');
      await tester.pumpAndSettle();
      expect(find.text('Allow AI explanations'), findsOneWidget);
      expect(requests, isEmpty);
      await app.read(preferencesProvider.notifier).update(aiConsent: true);
      await tester.pump();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final request = requests.single;
      expect(request.url.path, '/api/explanations');
      expect(request.headers['authorization'], 'Bearer fictional-token');
      expect(jsonDecode(request.body), {
        'principalMinor': 100000,
        'annualRateBps': 1200,
        'months': 3,
        'consent': true,
      });
      reply.complete(
        http.Response(jsonEncode({'source': 'ai', 'explanation': _prose}), 200),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('AI-selected wording'), findsOneWidget);
      expect(find.text(_prose), findsOneWidget);

      app.read(demoModeProvider.notifier).setMode(DemoMode.offline);
      await tester.pumpAndSettle();
      expect(requests, hasLength(1));
      expect(find.textContaining('That adds 30.00'), findsOneWidget);
      app.read(demoModeProvider.notifier).setMode(DemoMode.normal);
      await tester.pumpAndSettle();
      expect(requests, hasLength(2));
      expect(find.textContaining('AI unavailable'), findsOneWidget);
      expect(find.textContaining('explanation_unavailable'), findsNothing);
      expect(find.textContaining('1030.00 ETB'), findsWidgets);
      final retry = find.text('Retry explanation');
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(requests, hasLength(3));

      await app.read(preferencesProvider.notifier).update(aiConsent: false);
      await tester.pumpAndSettle();
      expect(find.textContaining('AI unavailable'), findsNothing);
      expect(find.text(_prose), findsNothing);
      expect(find.text('Calculated schedule'), findsOneWidget);
      expect(requests, hasLength(3));
    },
  );
}
