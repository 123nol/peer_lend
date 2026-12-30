import 'package:http/http.dart' as http;

import '../../../core/data/authenticated_api.dart';
import '../domain/repayment_commands.dart';

class HttpRepaymentCommands implements RepaymentCommands {
  HttpRepaymentCommands({
    required http.Client client,
    required Uri baseUri,
    required Future<String?> Function() loadIdToken,
    Duration timeout = const Duration(seconds: 10),
  }) : _api = AuthenticatedApi(client, baseUri, loadIdToken, timeout: timeout);

  HttpRepaymentCommands.withApi(this._api);

  final AuthenticatedApi _api;

  @override
  Future<String> record({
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
  Future<void> confirm({
    required String loanId,
    required String repaymentId,
  }) async {
    await _post(['loans', loanId, 'repayments', repaymentId, 'confirm'], {});
  }

  Future<String> _post(List<String> path, Map<String, Object> body) async {
    try {
      return await _api.resultId(path, body, 'repaymentId');
    } on ApiFailure catch (failure) {
      throw RepaymentCommandFailure(failure.message);
    }
  }
}
