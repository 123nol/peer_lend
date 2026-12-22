import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/lending_providers.dart';
import '../data/http_repayment_commands.dart';
import '../domain/repayment_commands.dart';

final repaymentCommandsProvider = Provider<RepaymentCommands?>((ref) {
  final api = ref.watch(authenticatedApiProvider);
  return api == null ? null : HttpRepaymentCommands.withApi(api);
});
