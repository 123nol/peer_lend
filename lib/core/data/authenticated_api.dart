import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiFailure implements Exception {
  const ApiFailure(this.message, {this.status});
  final String message;
  final int? status;
}

class AuthenticatedApi {
  AuthenticatedApi(
    this.client,
    this.baseUri,
    this.loadIdToken, {
    this.timeout = const Duration(seconds: 10),
  }) {
    if (baseUri.host.isEmpty ||
        baseUri.userInfo.isNotEmpty ||
        baseUri.hasQuery ||
        baseUri.hasFragment ||
        (baseUri.scheme != 'https' &&
            !(baseUri.scheme == 'http' &&
                const {
                  'localhost',
                  '127.0.0.1',
                  '::1',
                  '10.0.2.2',
                }.contains(baseUri.host)))) {
      throw ArgumentError.value(
        baseUri,
        'baseUri',
        'Use HTTPS or a local emulator.',
      );
    }
  }

  final http.Client client;
  final Uri baseUri;
  final Future<String?> Function() loadIdToken;
  final Duration timeout;

  Future<Map<String, dynamic>> post(
    List<String> path,
    Map<String, Object> body, {
    bool Function()? canSend,
  }) async {
    final String? token;
    try {
      token = await loadIdToken().timeout(timeout);
    } on Exception {
      throw const ApiFailure(
        'Could not check your session. Check your connection and try again.',
      );
    }
    if (token == null || token.isEmpty) {
      throw const ApiFailure('Sign in again to continue.', status: 401);
    }
    // Consent or the active account can change during token refresh.
    if (canSend != null && !canSend()) {
      throw const ApiFailure('Request cancelled.');
    }
    final endpoint = baseUri.replace(
      pathSegments: [
        ...baseUri.pathSegments.where((segment) => segment.isNotEmpty),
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
      response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on TimeoutException {
      throw const ApiFailure(
        'The service did not respond. Retry to check whether the update went through.',
      );
    } on http.ClientException {
      throw const ApiFailure(
        'Could not reach the service. Check your connection and retry.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiFailure(switch (response.statusCode) {
        400 || 422 => 'Check the values and try again.',
        401 => 'Your session expired. Sign in and try again.',
        403 => 'Your account cannot make this change.',
        404 => 'This record is no longer available.',
        409 => 'The record changed. Check the latest details and try again.',
        _ => 'The service could not complete the update. Try again.',
      }, status: response.statusCode);
    }
    try {
      final result = jsonDecode(response.body);
      if (result is Map<String, dynamic>) return result;
    } on FormatException {
      // A missing acknowledgment does not establish whether the write succeeded.
    }
    throw const ApiFailure(
      'Could not confirm the update. Retry to check whether it went through.',
    );
  }

  Future<String> resultId(
    List<String> path,
    Map<String, Object> body,
    String key,
  ) async {
    final value = (await post(path, body))[key];
    if (value is String && value.isNotEmpty) return value;
    throw const ApiFailure(
      'Could not confirm the update. Retry to check whether it went through.',
    );
  }
}
