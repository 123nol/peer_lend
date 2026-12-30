import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peer_lend/features/repayments/data/http_repayment_commands.dart';
import 'package:peer_lend/features/repayments/domain/repayment_commands.dart';

void main() {
  Future<String> record(RepaymentCommands commands) => commands.record(
    loanId: 'loan-1',
    instalmentId: 'instalment-1',
    amountMinor: 1200,
    paymentDate: '2026-12-20',
    operationId: 'repayment-1',
    note: '  Paid in cash  ',
  );

  HttpRepaymentCommands commands(
    MockClient client, {
    Future<String?> Function()? loadIdToken,
  }) => HttpRepaymentCommands(
    client: client,
    baseUri: Uri.parse('https://peer-lend.example.test/api/'),
    loadIdToken: loadIdToken ?? () async => 'test-id-token',
  );

  test('builds authenticated record and confirmation requests', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response('{"repaymentId":"saved"}', 200);
    });
    addTearDown(client.close);
    final repository = commands(client);
    expect(await record(repository), 'saved');
    await repository.confirm(loanId: 'loan-1', repaymentId: 'saved');

    expect(requests.map((request) => request.url.path), [
      '/api/loans/loan-1/repayments',
      '/api/loans/loan-1/repayments/saved/confirm',
    ]);
    for (final request in requests) {
      expect(request.method, 'POST');
      expect(request.followRedirects, isFalse);
      expect(
        request.headers.entries
            .singleWhere(
              (header) => header.key.toLowerCase() == 'authorization',
            )
            .value,
        'Bearer test-id-token',
      );
    }
    expect(jsonDecode(requests.first.body), {
      'instalmentId': 'instalment-1',
      'amountMinor': 1200,
      'recordedAt': '2026-12-20',
      'operationId': 'repayment-1',
      'note': 'Paid in cash',
    });
    expect(jsonDecode(requests.last.body), isEmpty);
  });

  test('requires a session before posting', () async {
    final client = MockClient(
      (_) async => throw StateError('Unexpected write'),
    );
    addTearDown(client.close);
    await expectLater(
      record(commands(client, loadIdToken: () async => null)),
      throwsA(isA<RepaymentCommandFailure>()),
    );
  });

  test('does not treat failed or malformed responses as success', () async {
    final answers = [
      http.Response('{"error":"insufficient_balance"}', 409),
      http.Response('{}', 200),
    ];
    final client = MockClient((_) async => answers.removeAt(0));
    addTearDown(client.close);
    final repository = commands(client);
    for (var i = 0; i < 2; i++) {
      await expectLater(
        record(repository),
        throwsA(isA<RepaymentCommandFailure>()),
      );
    }
  });

  test('translates a connection failure into a user-facing failure', () async {
    final client = MockClient(
      (_) async => throw http.ClientException('offline'),
    );
    addTearDown(client.close);
    await expectLater(
      record(commands(client)),
      throwsA(
        isA<RepaymentCommandFailure>().having(
          (failure) => failure.message,
          'message',
          contains('connection'),
        ),
      ),
    );
  });
}
