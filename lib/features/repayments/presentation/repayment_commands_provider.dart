import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../auth/presentation/auth_controller.dart';
import '../data/http_repayment_commands.dart';
import '../domain/repayment_commands.dart';

/// Set by the live app alongside its account-scoped Firestore readers.
final repaymentApiBaseUriProvider = Provider<Uri?>((ref) => null);

final repaymentCommandsProvider = Provider<RepaymentCommands?>((ref) {
  final baseUri = ref.watch(repaymentApiBaseUriProvider);
  if (baseUri == null) return null;
  final client = http.Client();
  ref.onDispose(client.close);
  return HttpRepaymentCommands(
    client: client,
    baseUri: baseUri,
    loadIdToken: ref.watch(authIdTokenProvider),
  );
});
