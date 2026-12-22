import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/features/loans/data/loan_document.dart';
import 'package:peer_lend/features/offers/data/offer_document.dart';
import 'package:peer_lend/features/offers/domain/offer.dart';
import 'package:peer_lend/features/requests/data/request_document.dart';
import 'package:peer_lend/features/requests/domain/loan_request.dart';

void main() {
  const terms = <String, dynamic>{
    'principalMinor': 100000,
    'annualRateBps': 1200,
    'termMonths': 3,
    'currency': 'ETB',
  };
  const participantIds = <String, dynamic>{
    'lenderId': 'lender',
    'borrowerId': 'borrower',
  };

  test('offer decoding keeps the terms revision and reservation status', () {
    final offer = decodeOfferDocument('offer-1', {
      'lenderId': 'lender',
      'lenderName': 'Sara',
      'terms': terms,
      'status': 'reserved',
      'version': 2,
    });
    expect(offer.version, 2);
    expect(offer.status, OfferStatus.reserved);
    expect(offer.terms.principalMinor, 100000);
  });

  test('request decoding preserves the participant IDs and captured terms', () {
    final createdAt = DateTime.utc(2026, 1, 31, 12);
    final request = decodeRequestDocument('request-1', {
      ...participantIds,
      'offerId': 'offer-1',
      'borrowerName': 'Abel',
      'termsSnapshot': terms,
      'status': 'approved',
      'createdAt': createdAt,
    });
    expect(request.borrowerId, 'borrower');
    expect(request.lenderId, 'lender');
    expect(request.termsSnapshot.principalMinor, 100000);
    expect(request.status, RequestStatus.approved);
    expect(request.createdAt, createdAt);
  });

  test(
    'loan decoding preserves the local instalment date and overdue boundary',
    () {
      final loan = decodeLoanDocument('request-1', {
        ...participantIds,
        'requestId': 'request-1',
        'termsSnapshot': terms,
        'startDate': DateTime.utc(2026, 1, 31, 12),
        'instalments': [
          {'id': 'request-1-0', 'dueDate': '2026-02-28', 'amountMinor': 34333},
        ],
      });
      final instalment = loan.instalments.single;
      expect(instalment.dueDate, DateTime(2026, 2, 28));
      expect(instalment.amountMinor, 34333);
      expect(instalment.isOverdueOn(DateTime(2026, 2, 28, 12)), isFalse);
      expect(instalment.isOverdueOn(DateTime(2026, 3, 1)), isTrue);
    },
  );
}
