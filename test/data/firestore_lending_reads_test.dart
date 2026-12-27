import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart'
    as platform;
import 'package:firebase_core/firebase_core.dart' show FirebaseApp;
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/core/data/firestore_lending_reads.dart';
import 'package:peer_lend/features/loans/data/local/cached_loan_reader.dart';
import 'package:peer_lend/features/offers/domain/offer.dart';
import 'package:peer_lend/features/repayments/domain/repayment.dart';

void main() {
  group('FirestoreLendingReads', () {
    var appNumber = 0;
    late _FirestorePlatform firestore;
    late FirestoreLendingReads reads;

    setUp(() {
      final app = _FirebaseApp('lending-reads-${appNumber++}');
      firestore = _FirestorePlatform(appInstance: app);
      platform.FirebaseFirestorePlatform.instance = firestore;
      reads = FirestoreLendingReads(FirebaseFirestore.instanceFor(app: app));
    });

    test(
      'queries available or owned offers and ignores cached updates',
      () async {
        final offers = firestore.stubCollection(
          'offers',
          initial: _QuerySnapshot([_offer('available', 1)]),
          updates: [
            _QuerySnapshot([_offer('reserved', 2)], isFromCache: true),
            _QuerySnapshot([_offer('reserved', 3)]),
          ],
        );
        final snapshots = await reads.watchOffers('lender').toList();

        expect(
          offers.filters.single.toJson(),
          Filter.or(
            Filter('status', isEqualTo: 'available'),
            Filter('lenderId', isEqualTo: 'lender'),
          ).toJson(),
        );
        expect(snapshots.map((offers) => offers.single.version), [1, 3]);
        expect(snapshots.first.single.id, 'offer-1');
        expect(snapshots.first.single.terms.principalMinor, 100000);
        expect(snapshots.last.single.status, OfferStatus.reserved);
      },
    );

    test('maps a denied offer detail to null', () async {
      firestore.stubCollection(
        'offers',
        documentErrors: {'private-offer': 'permission-denied'},
      );

      expect(await reads.watchOffer('private-offer').toList(), [null]);
    });

    test(
      'scopes requests to the participant and sorts decoded timestamps',
      () async {
        final earlier = DateTime.utc(2026, 12, 20, 12);
        final later = DateTime.utc(2026, 12, 22, 12);
        final requests = firestore.stubCollection(
          'requests',
          initial: _QuerySnapshot([
            _request('later', later),
            _request('earlier', earlier),
          ]),
        );
        final results = await reads.watchRequests('borrower').first;

        expect(requests.conditions, [
          [
            FieldPath.fromString('participantIds'),
            'array-contains',
            'borrower',
          ],
        ]);
        expect(results.map((request) => request.id), ['earlier', 'later']);
        expect(results.first.createdAt, earlier.toLocal());
        expect(results.first.borrowerId, 'borrower');
      },
    );

    test('loads scoped loans and maps their repayment history', () async {
      final start = DateTime.utc(2026, 12, 20, 12);
      final loans = firestore.stubCollection(
        'loans',
        initial: _QuerySnapshot([
          _Document('loan-1', {
            'requestId': 'request-1',
            'lenderId': 'lender',
            'borrowerId': 'borrower',
            'termsSnapshot': _terms,
            'startDate': Timestamp.fromDate(start),
            'instalments': [
              {
                'id': 'instalment-1',
                'dueDate': '2027-01-20',
                'amountMinor': 34333,
              },
            ],
          }),
        ]),
      );
      final repayments = firestore.stubCollection(
        'repayments',
        initial: _QuerySnapshot([
          _Document('repayment-1', {
            'loanId': 'loan-1',
            'instalmentId': 'instalment-1',
            'amountMinor': 1200,
            'recordedBy': 'borrower',
            'recordedAt': Timestamp.fromDate(DateTime.utc(2027, 1, 19, 23)),
            'status': 'confirmed',
          }),
        ]),
      );
      final snapshot = (await reads.fetchLoans('borrower')).single;

      expect(loans.conditions, [
        [FieldPath.fromString('participantIds'), 'array-contains', 'borrower'],
      ]);
      expect(repayments.conditions, [
        [FieldPath.fromString('loanId'), '==', 'loan-1'],
      ]);
      expect(snapshot.loan.startDate, start.toLocal());
      expect(snapshot.loan.instalments.single.dueDate, DateTime(2027, 1, 20));
      expect(snapshot.repayments.single.amountMinor, 1200);
      expect(snapshot.repayments.single.recordedAt, DateTime(2027, 1, 19));
      expect(snapshot.repayments.single.status, ConfirmationStatus.confirmed);
    });

    test('maps a Firestore outage to LoanSourceUnavailable', () async {
      firestore.stubCollection(
        'loans',
        readError: FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unavailable',
        ),
      );
      await expectLater(
        reads.fetchLoans('lender'),
        throwsA(isA<LoanSourceUnavailable>()),
      );
    });
  });
}

const _terms = {
  'principalMinor': 100000,
  'annualRateBps': 1200,
  'termMonths': 3,
  'currency': 'ETB',
};

_Document _offer(String status, int version) => _Document('offer-1', {
  'lenderId': 'lender',
  'lenderName': 'Sara',
  'terms': _terms,
  'status': status,
  'version': version,
});

_Document _request(String id, DateTime createdAt) => _Document(id, {
  'offerId': 'offer-1',
  'lenderId': 'lender',
  'borrowerId': 'borrower',
  'borrowerName': 'Abel',
  'termsSnapshot': _terms,
  'createdAt': Timestamp.fromDate(createdAt),
  'status': 'approved',
});

class _FirebaseApp extends Fake implements FirebaseApp {
  _FirebaseApp(this.name);

  @override
  final String name;
}

class _FirestorePlatform extends platform.FirebaseFirestorePlatform {
  _FirestorePlatform({required super.appInstance});

  final _collections = <String, _Collection>{};

  _Collection stubCollection(
    String path, {
    _QuerySnapshot initial = const _QuerySnapshot([]),
    List<_QuerySnapshot> updates = const [],
    Map<String, String> documentErrors = const {},
    FirebaseException? readError,
  }) {
    return _collections[path] = _Collection(
      this,
      path,
      initial: initial,
      updates: updates,
      documentErrors: documentErrors,
      readError: readError,
    );
  }

  @override
  platform.FirebaseFirestorePlatform delegateFor({
    required FirebaseApp app,
    required String databaseId,
  }) => this;

  @override
  platform.CollectionReferencePlatform collection(String path) =>
      _collections[path]!;
}

class _Collection extends platform.CollectionReferencePlatform {
  _Collection(
    super.firestore,
    super.path, {
    required this.initial,
    required this.updates,
    required this.documentErrors,
    required this.readError,
  });

  final _QuerySnapshot initial;
  final List<_QuerySnapshot> updates;
  final Map<String, String> documentErrors;
  final FirebaseException? readError;
  final conditions = <List<dynamic>>[];
  final filters = <platform.FilterPlatformInterface>[];

  @override
  Map<String, dynamic> get parameters => {'where': conditions};

  @override
  platform.QueryPlatform where(List<List<dynamic>> conditions) {
    this.conditions
      ..clear()
      ..addAll(conditions);
    return this;
  }

  @override
  platform.QueryPlatform whereFilter(platform.FilterPlatformInterface filter) {
    filters.add(filter);
    return this;
  }

  @override
  Future<platform.QuerySnapshotPlatform> get([
    GetOptions options = const GetOptions(),
  ]) async {
    expect(options.source, Source.server);
    if (readError case final error?) throw error;
    return _snapshot(initial);
  }

  @override
  Stream<platform.QuerySnapshotPlatform> snapshots({
    bool includeMetadataChanges = false,
    required ListenSource listenSource,
  }) {
    expect(includeMetadataChanges, isTrue);
    return Stream.fromIterable(updates).map(_snapshot);
  }

  @override
  platform.DocumentReferencePlatform doc([String? id]) =>
      _UnreadableDocument(firestore, '$path/$id', documentErrors[id]!);

  platform.QuerySnapshotPlatform _snapshot(_QuerySnapshot snapshot) {
    return platform.QuerySnapshotPlatform(
      [
        for (final doc in snapshot.documents)
          platform.DocumentSnapshotPlatform(
            firestore,
            '$path/${doc.id}',
            doc.fields,
            platform.InternalSnapshotMetadata(
              hasPendingWrites: false,
              isFromCache: snapshot.isFromCache,
            ),
          ),
      ],
      const [],
      platform.SnapshotMetadataPlatform(false, snapshot.isFromCache),
    );
  }
}

class _QuerySnapshot {
  const _QuerySnapshot(this.documents, {this.isFromCache = false});

  final List<_Document> documents;
  final bool isFromCache;
}

class _Document {
  _Document(this.id, this.fields);

  final String id;
  final Map<String, Object?> fields;
}

class _UnreadableDocument extends platform.DocumentReferencePlatform {
  _UnreadableDocument(super.firestore, super.path, this.code);

  final String code;

  @override
  Future<platform.DocumentSnapshotPlatform> get([
    GetOptions options = const GetOptions(),
  ]) async {
    expect(options.source, Source.server);
    throw FirebaseException(plugin: 'cloud_firestore', code: code);
  }
}
