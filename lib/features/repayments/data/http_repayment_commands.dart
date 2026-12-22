import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/repayment_commands.dart';

class HttpRepaymentCommands implements RepaymentCommands {
  HttpRepaymentCommands({
    required http.Client client,
    required Uri baseUri,
    required Future<String?> Function() loadIdToken,
    Duration timeout = const Duration(seconds: 10),
  }) : this._(client, baseUri, loadIdToken, timeout);

  HttpRepaymentCommands._(
    this._client,
    this._baseUri,
    this._loadIdToken,
    this._timeout,
  ) {
    if (_baseUri.host.isEmpty ||
        _baseUri.userInfo.isNotEmpty ||
        _baseUri.hasQuery ||
        _baseUri.hasFragment ||
        (_baseUri.scheme != 'https' &&
            !(_baseUri.scheme == 'http' &&
                const {
                  'localhost',
                  '127.0.0.1',
                  '::1',
                  '10.0.2.2',
                }.contains(_baseUri.host)))) {
      throw ArgumentError.value(
        _baseUri,
        'baseUri',
        'Use HTTPS or a local emulator.',
      );
    }
  }

  final http.Client _client;
  final Uri _baseUri;
  final Future<String?> Function() _loadIdToken;
  final Duration _timeout;

  @override
  Future<void> record({
    required String loanId,
    required String instalmentId,
    required int amountMinor,
    required String paymentDate,
    required String operationId,
    required String note,
  }) => _post(
    ['loans', loanId, 'repayments'],
    {
      'instalmentId': instalmentId,
      'amountMinor': amountMinor,
      'recordedAt': paymentDate,
      'operationId': operationId,
      'note': note.trim(),
    },
  );

  @override
  Future<void> confirm({required String loanId, required String repaymentId}) =>
      _post(['loans', loanId, 'repayments', repaymentId, 'confirm'], {});

  Future<void> _post(List<String> path, Map<String, Object> body) async {
    final String? token;
    try {
      token = await _loadIdToken().timeout(_timeout);
    } on Exception {
      throw const RepaymentCommandFailure(
        'Could not check your session. Check your connection and try again.',
      );
    }
    if (token == null || token.isEmpty) {
      throw const RepaymentCommandFailure('Sign in to update repayments.');
    }

    final endpoint = _baseUri.replace(
      pathSegments: [
        ..._baseUri.pathSegments.where((segment) => segment.isNotEmpty),
        ...path,
      ],
    );
    final request = http.Request('POST', endpoint)
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(body);

    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(_timeout);
    } on TimeoutException {
      throw const RepaymentCommandFailure(
        'The service did not respond. Retry to check whether the update went through.',
      );
    } on http.ClientException {
      throw const RepaymentCommandFailure(
        'Could not reach the repayment service. Check your connection and retry.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw RepaymentCommandFailure(switch (response.statusCode) {
        400 || 422 => 'Check the repayment amount, date, and instalment.',
        401 => 'Your session expired. Sign in and try again.',
        403 => 'You cannot make this change to the repayment.',
        404 => 'The loan, instalment, or repayment was not found.',
        409 => 'The repayment conflicts with an existing record. Check the latest balance.',
        _ => 'The repayment service could not complete the update. Try again.',
      });
    }

    try {
      final result = jsonDecode(response.body);
      if (result is Map<String, dynamic> &&
          result['repaymentId'] is String &&
          (result['repaymentId'] as String).isNotEmpty) {
        return;
      }
    } on FormatException {
      // The write may have succeeded even if its acknowledgment was lost.
    }
    throw const RepaymentCommandFailure(
      'Could not confirm the update. Retry to check whether it went through.',
    );
  }
}
