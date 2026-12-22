import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/loans/data/loan_document.dart';
import '../../features/loans/data/local/cached_loan_reader.dart';
import '../../features/loans/data/local/loan_snapshot.dart';
import '../../features/offers/data/offer_document.dart';
import '../../features/offers/domain/offer.dart';
import '../../features/repayments/domain/repayment.dart';
import '../../features/requests/data/request_document.dart';
import '../../features/requests/domain/loan_request.dart';

abstract interface class LendingReads {
  Stream<List<Offer>> watchOffers(String uid);
  Stream<Offer?> watchOffer(String id);
  Stream<List<LoanRequest>> watchRequests(String uid);
  Future<List<LoanSnapshot>> fetchLoans(String uid);
}

class FirestoreLendingReads implements LendingReads {
  FirestoreLendingReads(this._firestore);

  final FirebaseFirestore _firestore;
  static const _server = GetOptions(source: Source.server);
  static const _timeout = Duration(seconds: 8);

  @override
  Stream<List<Offer>> watchOffers(String uid) async* {
    final query = _firestore
        .collection('offers')
        .where(
          Filter.or(
            Filter('status', isEqualTo: 'available'),
            Filter('lenderId', isEqualTo: uid),
          ),
        );
    yield _offers(await query.get(_server).timeout(_timeout));
    yield* query
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.isFromCache)
        .map(_offers);
  }

  List<Offer> _offers(QuerySnapshot<Map<String, dynamic>> snapshot) => [
    for (final doc in snapshot.docs) decodeOfferDocument(doc.id, doc.data()),
  ];

  @override
  Stream<Offer?> watchOffer(String id) async* {
    final reference = _firestore.collection('offers').doc(id);
    try {
      yield _offer(await reference.get(_server).timeout(_timeout));
      yield* reference
          .snapshots(includeMetadataChanges: true)
          .where((snapshot) => !snapshot.metadata.isFromCache)
          .map(_offer);
    } on FirebaseException catch (error) {
      if (error.code != 'permission-denied') rethrow;
      yield null;
    }
  }

  Offer? _offer(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    return data == null ? null : decodeOfferDocument(doc.id, data);
  }

  @override
  Stream<List<LoanRequest>> watchRequests(String uid) async* {
    final query = _firestore
        .collection('requests')
        .where('participantIds', arrayContains: uid);
    yield _requests(await query.get(_server).timeout(_timeout));
    yield* query
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.isFromCache)
        .map(_requests);
  }

  List<LoanRequest> _requests(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final requests = [
      for (final doc in snapshot.docs)
        decodeRequestDocument(doc.id, {
          ...doc.data(),
          'createdAt': (doc['createdAt'] as Timestamp).toDate(),
        }),
    ];
    return requests..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  @override
  Future<List<LoanSnapshot>> fetchLoans(String uid) async {
    try {
      final loans = await _firestore
          .collection('loans')
          .where('participantIds', arrayContains: uid)
          .get(_server)
          .timeout(_timeout);
      return await Future.wait(
        loans.docs.map((doc) async {
          final loan = decodeLoanDocument(doc.id, {
            ...doc.data(),
            'startDate': (doc['startDate'] as Timestamp).toDate(),
          });
          final history = await _firestore
              .collection('repayments')
              .where('loanId', isEqualTo: doc.id)
              .get(_server)
              .timeout(_timeout);
          return LoanSnapshot(
            loan,
            history.docs.map((payment) {
              final data = payment.data();
              return Repayment(
                id: payment.id,
                loanId: data['loanId'] as String,
                instalmentId: data['instalmentId'] as String,
                amountMinor: data['amountMinor'] as int,
                recordedBy: data['recordedBy'] as String,
                recordedAt: _repaymentDate(data['recordedAt'] as Timestamp),
                status: ConfirmationStatus.values.byName(
                  data['status'] as String,
                ),
                note: data['note'] as String? ?? '',
              );
            }),
          );
        }),
      );
    } on TimeoutException {
      throw const LoanSourceUnavailable();
    } on FirebaseException catch (error) {
      if (const {'unavailable', 'deadline-exceeded'}.contains(error.code)) {
        throw const LoanSourceUnavailable();
      }
      rethrow;
    }
  }

  DateTime _repaymentDate(Timestamp value) {
    final date = value.toDate().toUtc();
    return DateTime(date.year, date.month, date.day);
  }
}
