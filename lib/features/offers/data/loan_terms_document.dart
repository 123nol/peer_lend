import '../domain/offer.dart';

LoanTerms decodeLoanTerms(Object? value) {
  if (value is! Map<String, dynamic> ||
      value['principalMinor'] is! int ||
      value['annualRateBps'] is! int ||
      value['termMonths'] is! int ||
      value['currency'] is! String) {
    throw const FormatException('Invalid stored loan terms');
  }
  return LoanTerms(
    principalMinor: value['principalMinor'] as int,
    annualRateBps: value['annualRateBps'] as int,
    termMonths: value['termMonths'] as int,
    currency: value['currency'] as String,
  );
}
