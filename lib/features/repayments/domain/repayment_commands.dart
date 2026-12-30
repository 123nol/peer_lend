abstract interface class RepaymentCommands {
  Future<String> record({
    required String loanId,
    required String instalmentId,
    required int amountMinor,
    required String paymentDate,
    required String operationId,
    required String note,
  });

  Future<void> confirm({required String loanId, required String repaymentId});
}

class RepaymentCommandFailure implements Exception {
  const RepaymentCommandFailure(this.message);

  final String message;
}
