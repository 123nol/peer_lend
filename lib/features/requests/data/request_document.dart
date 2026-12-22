import '../../offers/data/loan_terms_document.dart';
import '../domain/loan_request.dart';

/// The Firestore adapter converts its timestamp to [DateTime] before decoding.
LoanRequest decodeRequestDocument(String id, Map<String, dynamic> data) {
  return LoanRequest(
    id: id,
    offerId: data['offerId'] as String,
    lenderId: data['lenderId'] as String,
    borrowerId: data['borrowerId'] as String,
    borrowerName: data['borrowerName'] as String,
    termsSnapshot: decodeLoanTerms(data['termsSnapshot']),
    createdAt: data['createdAt'] as DateTime,
    status: RequestStatus.values.byName(data['status'] as String),
  );
}
