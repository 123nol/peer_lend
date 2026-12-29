import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/repayment_preview_repository.dart';

class HttpRepaymentPreviewRepository implements RepaymentPreviewRepository {
  HttpRepaymentPreviewRepository(this.client, this.endpoint);

  final http.Client client;
  final Uri endpoint;

  @override
  Future<RepaymentPreview> preview({
    required int principalMinor,
    required int annualRateBps,
    required int months,
  }) async {
    final response = await client
        .post(
          endpoint,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'principalMinor': principalMinor,
            'annualRateBps': annualRateBps,
            'months': months,
          }),
        )
        .timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) {
      throw http.ClientException(
        'Preview failed (${response.statusCode})',
        endpoint,
      );
    }
    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic> ||
        data['totalMinor'] is! int ||
        data['installmentsMinor'] is! List ||
        (data['installmentsMinor'] as List).any((item) => item is! int)) {
      throw const FormatException('Invalid repayment preview');
    }
    return RepaymentPreview(
      totalMinor: data['totalMinor'] as int,
      installmentsMinor: List<int>.unmodifiable(
        data['installmentsMinor'] as List,
      ),
    );
  }
}
