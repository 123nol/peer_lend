import '../../../core/data/authenticated_api.dart';
import '../domain/offer.dart';

class HttpOfferCommands {
  HttpOfferCommands(this._api);
  final AuthenticatedApi _api;

  Future<String> save(
    LoanTerms terms, {
    required String operationId,
    Offer? existing,
  }) => _api.resultId(
    existing == null ? ['offers'] : ['offers', existing.id, 'edit'],
    {
      'terms': {
        'principalMinor': terms.principalMinor,
        'annualRateBps': terms.annualRateBps,
        'termMonths': terms.termMonths,
        'currency': terms.currency,
      },
      if (existing == null)
        'operationId': operationId
      else
        'expectedVersion': existing.version,
    },
    'offerId',
  );
}
