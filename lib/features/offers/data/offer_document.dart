import '../domain/offer.dart';
import 'loan_terms_document.dart';

Offer decodeOfferDocument(String id, Map<String, dynamic> data) {
  return Offer(
    id: id,
    lenderId: data['lenderId'] as String,
    lenderName: data['lenderName'] as String,
    terms: decodeLoanTerms(data['terms']),
    status: OfferStatus.values.byName(data['status'] as String),
    version: data['version'] as int,
  );
}
