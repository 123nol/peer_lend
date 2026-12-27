class RepaymentPreview {
  const RepaymentPreview({
    required this.totalMinor,
    required this.installmentsMinor,
  });

  final int totalMinor;
  final List<int> installmentsMinor;
}

abstract interface class RepaymentPreviewRepository {
  Future<RepaymentPreview> preview({
    required int principalMinor,
    required int annualRateBps,
    required int months,
  });
}
