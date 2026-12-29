import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peer_lend/core/data/authenticated_api.dart';
import 'package:peer_lend/core/providers/lending_providers.dart';
import 'package:peer_lend/features/offers/domain/offer.dart';

const _offer = Offer(
  id: 'offer-1',
  lenderId: 'lender',
  lenderName: 'Sara',
  version: 3,
  terms: LoanTerms(principalMinor: 100000, annualRateBps: 1200, termMonths: 3),
);

void main() {
  test(
    'lending commands send the authenticated request and approval sequence',
    () async {
      final requests = <http.Request>[];
      final responses = [
        http.Response('{"requestId":"request-1"}', 200),
        http.Response('{}', 200),
        http.Response('{"loanId":"loan-1"}', 200),
      ];
      final commands = _commands(
        MockClient((request) async {
          requests.add(request);
          return responses.removeAt(0);
        }),
      );

      await commands.request(_offer, 'send-request-1');
      await commands.decide('request-1', approve: true);
      expect(await commands.confirm('request-1'), 'loan-1');

      expect(requests.map((request) => request.url.path), [
        '/api/offers/offer-1/requests',
        '/api/requests/request-1/decision',
        '/api/requests/request-1/confirm',
      ]);
      expect(requests.map((request) => jsonDecode(request.body)), [
        {'operationId': 'send-request-1', 'expectedOfferVersion': 3},
        {'approve': true},
        {},
      ]);
      for (final request in requests) {
        expect(request.method, 'POST');
        expect(request.headers['authorization'], 'Bearer fixture-token');
      }
    },
  );

  test(
    'lending commands surface stale terms and missing confirmation IDs',
    () async {
      final responses = [
        http.Response('{"error":"stale_offer"}', 409),
        http.Response('{}', 200),
      ];
      final commands = _commands(
        MockClient((_) async => responses.removeAt(0)),
      );

      await expectLater(
        commands.request(_offer, 'send-request-1'),
        throwsA(
          isA<ApiFailure>().having((error) => error.status, 'status', 409),
        ),
      );
      await expectLater(
        commands.confirm('request-1'),
        throwsA(
          isA<ApiFailure>().having(
            (error) => error.message,
            'message',
            contains('Could not confirm the update'),
          ),
        ),
      );
    },
  );
}

LendingCommands _commands(MockClient client) {
  addTearDown(client.close);
  final app = ProviderContainer(
    overrides: [
      authenticatedApiProvider.overrideWithValue(
        AuthenticatedApi(
          client,
          Uri.parse('https://peer-lend.example.test/api/'),
          () async => 'fixture-token',
        ),
      ),
    ],
  );
  addTearDown(app.dispose);
  return app.read(lendingCommandsProvider);
}
