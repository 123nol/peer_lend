import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/providers/lending_providers.dart';
import '../data/http_repayment_preview_repository.dart';
import '../domain/repayment_preview_repository.dart';

final repaymentPreviewRepositoryProvider = Provider<RepaymentPreviewRepository>(
  (ref) {
    final client = http.Client();
    ref.onDispose(client.close);
    return HttpRepaymentPreviewRepository(
      client,
      ref.watch(peerLendApiUriProvider).resolve('/repayment-preview'),
    );
  },
);
