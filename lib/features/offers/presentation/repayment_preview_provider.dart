import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../data/http_repayment_preview_repository.dart';
import '../domain/repayment_preview_repository.dart';

final repaymentPreviewRepositoryProvider = Provider<RepaymentPreviewRepository>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  const baseUrl = String.fromEnvironment(
    'PEERLEND_API_URL',
    defaultValue: 'http://127.0.0.1:8081',
  );
  return HttpRepaymentPreviewRepository(
    client,
    Uri.parse(baseUrl).resolve('/repayment-preview'),
  );
});