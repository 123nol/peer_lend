import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peer_lend/core/data/authenticated_api.dart';
import 'package:peer_lend/features/offers/data/http_offer_commands.dart';
import 'package:peer_lend/features/offers/domain/offer.dart';

void main() {
  test(
    'offer writes send a token and carry the operation or terms revision',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return http.Response('{"offerId":"offer-1"}', 200);
      });
      addTearDown(client.close);
      final commands = HttpOfferCommands(
        AuthenticatedApi(
          client,
          Uri.parse('http://127.0.0.1:8081'),
          () async => 'test-token',
        ),
      );
      const terms = LoanTerms(
        principalMinor: 10000,
        annualRateBps: 200,
        termMonths: 3,
      );
      const offer = Offer(
        id: 'offer-1',
        lenderId: 'sara',
        lenderName: 'Sara',
        terms: terms,
        version: 2,
      );
      expect(await commands.save(terms, operationId: 'publish-1'), offer.id);
      expect(
        await commands.save(terms, operationId: 'unused', existing: offer),
        offer.id,
      );
      expect(requests.map((request) => request.url.path), [
        '/offers',
        '/offers/offer-1/edit',
      ]);
      expect(
        requests.map((request) => request.headers['authorization']),
        everyElement('Bearer test-token'),
      );
      final publish = jsonDecode(requests.first.body) as Map<String, dynamic>;
      final edit = jsonDecode(requests.last.body) as Map<String, dynamic>;
      expect(publish['operationId'], 'publish-1');
      expect(edit['expectedVersion'], 2);
      expect(edit.containsKey('operationId'), isFalse);
      expect(edit['terms'], {
        'principalMinor': 10000,
        'annualRateBps': 200,
        'termMonths': 3,
        'currency': 'ETB',
      });
    },
  );
  test('a stale offer revision reports conflict rather than success', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/offers/offer-1/edit');
      return http.Response('{"error":"stale_version"}', 409);
    });
    addTearDown(client.close);
    final commands = HttpOfferCommands(
      AuthenticatedApi(
        client,
        Uri.parse('http://127.0.0.1:8081'),
        () async => 'test-token',
      ),
    );
    const terms = LoanTerms(
      principalMinor: 10000,
      annualRateBps: 200,
      termMonths: 3,
    );
    const offer = Offer(
      id: 'offer-1',
      lenderId: 'sara',
      lenderName: 'Sara',
      terms: terms,
      version: 2,
    );
    await expectLater(
      commands.save(terms, operationId: 'unused', existing: offer),
      throwsA(
        isA<ApiFailure>().having((failure) => failure.status, 'status', 409),
      ),
    );
  });
}
