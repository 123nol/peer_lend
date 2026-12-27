import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peer_lend/features/offers/data/http_repayment_preview_repository.dart';

void main() {
  group('HttpRepaymentPreviewRepository', () {
    final endpoint = Uri.parse(
      'https://peer-lend.example.test/repayment-preview',
    );

    Future<void> expectFailedPreview(
      MockClientHandler respond,
      Matcher failure,
    ) async {
      final client = MockClient(respond);
      addTearDown(client.close);
      final repository = HttpRepaymentPreviewRepository(client, endpoint);
      await expectLater(
        repository.preview(
          principalMinor: 100000,
          annualRateBps: 1200,
          months: 3,
        ),
        throwsA(failure),
      );
    }

    test('posts the terms and decodes the repayment preview', () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url, endpoint);
        expect(request.headers['content-type'], contains('application/json'));
        expect(jsonDecode(request.body), {
          'principalMinor': 100000,
          'annualRateBps': 1200,
          'months': 3,
        });
        return http.Response(
          '{"totalMinor":103000,"installmentsMinor":[34333,34333,34334]}',
          200,
        );
      });
      addTearDown(client.close);
      final repository = HttpRepaymentPreviewRepository(client, endpoint);

      final preview = await repository.preview(
        principalMinor: 100000,
        annualRateBps: 1200,
        months: 3,
      );

      expect(preview.totalMinor, 103000);
      expect(preview.installmentsMinor, [34333, 34333, 34334]);
    });

    test('reports a failed HTTP status with the preview endpoint', () async {
      await expectFailedPreview(
        (_) async => http.Response('{"error":"invalid_terms"}', 400),
        isA<http.ClientException>()
            .having((error) => error.uri, 'uri', endpoint)
            .having((error) => error.message, 'message', contains('400')),
      );
    });

    test('rejects a response with a non-integer instalment', () async {
      await expectFailedPreview(
        (_) async => http.Response(
          '{"totalMinor":103000,"installmentsMinor":[34333,34333,"34334"]}',
          200,
        ),
        isA<FormatException>(),
      );
    });

    test('propagates a transport failure', () async {
      final disconnected = http.ClientException('offline', endpoint);
      await expectFailedPreview(
        (_) async => throw disconnected,
        same(disconnected),
      );
    });

    testWidgets('times out after eight seconds without a response', (
      tester,
    ) async {
      final response = Completer<http.Response>();
      final client = MockClient((_) => response.future);
      addTearDown(client.close);
      final repository = HttpRepaymentPreviewRepository(client, endpoint);
      var completed = false;
      final result = repository
          .preview(principalMinor: 100000, annualRateBps: 1200, months: 3)
          .whenComplete(() => completed = true);
      final timesOut = expectLater(
        result,
        throwsA(
          isA<TimeoutException>().having(
            (error) => error.duration,
            'duration',
            const Duration(seconds: 8),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 7999));
      expect(completed, isFalse);

      await tester.pump(const Duration(milliseconds: 1));
      expect(completed, isTrue);
      await timesOut;
    });
  });
}
