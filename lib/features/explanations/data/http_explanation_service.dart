import '../../../core/data/authenticated_api.dart';
import '../../offers/domain/offer.dart';
import '../domain/explanation_service.dart';

class HttpExplanationService implements ExplanationService {
  const HttpExplanationService(this.api);
  final AuthenticatedApi api;

  @override
  Future<String> explain(
    LoanTerms terms, {
    required bool Function() hasConsent,
  }) async {
    if (!hasConsent()) throw const ApiFailure('Consent required.');
    final result = await api.post(
      ['explanations'],
      {
        'consent': true,
        'principalMinor': terms.principalMinor,
        'annualRateBps': terms.annualRateBps,
        'months': terms.termMonths,
      },
      canSend: hasConsent,
    );
    final text = result['explanation'];
    if (result['source'] != 'ai' ||
        text is! String ||
        text.trim().isEmpty ||
        text.length > 460 ||
        RegExp(r'[^a-zA-Z ,.]').hasMatch(text)) {
      throw const ApiFailure('Invalid explanation.');
    }
    return text;
  }
}
