// Drafted with ChatGPT. Student review and verification required before submission.
import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_lend/features/loans/data/local/cached_loan_reader.dart';
import 'package:peer_lend/features/loans/data/local/drift_loan_cache.dart';
import 'package:peer_lend/features/loans/data/local/loan_snapshot.dart';
import 'package:peer_lend/features/loans/domain/loan.dart';
import 'package:peer_lend/features/offers/domain/offer.dart';
import 'package:peer_lend/features/repayments/domain/repayment.dart';

final date = DateTime(2027, 1, 31);

LoanSnapshot fixture() => LoanSnapshot(
  Loan(
    id: 'loan-1',
    requestId: 'request-1',
    lenderId: 'lender',
    borrowerId: 'borrower',
    termsSnapshot: const LoanTerms(
      principalMinor: 100000,
      annualRateBps: 1200,
      termMonths: 1,
    ),
    startDate: date,
    instalments: [
      Instalment(
        id: 'instalment-1',
        dueDate: DateTime(2027, 2, 28),
        amountMinor: 101000,
      ),
    ],
  ),
  [
    Repayment(
      id: 'repayment-1',
      loanId: 'loan-1',
      instalmentId: 'instalment-1',
      amountMinor: 10000,
      recordedBy: 'borrower',
      recordedAt: date,
      status: ConfirmationStatus.confirmed,
      note: 'Not persisted',
      hasDemoReceipt: true,
    ),
  ],
);

void main() {
  test(
    'file reopens with schedule and history, and clears one account only',
    () async {
      final dir = await Directory.systemTemp.createTemp('peer_lend_cache_');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/loans.sqlite');
      final before = DriftLoanCache(NativeDatabase(file));
      try {
        await before.replaceAccount('borrower', [fixture()], date);
        await before.replaceAccount('lender', [fixture()], date);
      } finally {
        await before.close();
      }
      final after = DriftLoanCache(NativeDatabase(file));
      addTearDown(after.close);
      expect(await after.read('unrelated'), isNull);
      final saved = (await after.read('borrower'))!.loans.single;
      expect(saved.loan.instalments.single.dueDate, DateTime(2027, 2, 28));
      expect(saved.repayments.single.status, ConfirmationStatus.confirmed);
      expect(saved.repayments.single.amountMinor, 10000);
      expect(saved.repayments.single.note, isEmpty);
      expect(saved.repayments.single.hasDemoReceipt, isFalse);
      await after.clearAccount('borrower');
      expect(await after.read('borrower'), isNull);
      expect((await after.read('lender'))!.loans.single.loan.id, 'loan-1');
    },
  );

  test('transport failure falls back, access errors do not', () async {
    final cache = DriftLoanCache(NativeDatabase.memory());
    addTearDown(cache.close);
    var attempt = 0;
    final reader = CachedLoanReader('borrower', cache, (_) async {
      switch (attempt++) {
        case 0:
          return [fixture()];
        case 1:
          throw const LoanSourceUnavailable();
        default:
          throw StateError('Forbidden');
      }
    });
    final online = await reader.refresh();
    expect(online.isStale, isFalse);
    final offline = await reader.refresh();
    expect(offline.isStale, isTrue);
    expect(offline.find('loan-1'), isNotNull);
    expect(offline.snapshot.refreshedAt, online.snapshot.refreshedAt);
    await expectLater(reader.refresh(), throwsStateError);
    expect((await cache.read('borrower'))!.loans, hasLength(1));
  });

  test('a successful empty response replaces the old loans', () async {
    final cache = DriftLoanCache(NativeDatabase.memory());
    addTearDown(cache.close);
    await cache.replaceAccount('borrower', [fixture()], date);
    final reader = CachedLoanReader('borrower', cache, (_) async => []);
    expect((await reader.refresh()).snapshot.loans, isEmpty);
    expect((await cache.read('borrower'))!.loans, isEmpty);
  });

  test(
    'sign-out prevents an in-flight fetch from restoring cleared data',
    () async {
      final cache = DriftLoanCache(NativeDatabase.memory());
      addTearDown(cache.close);
      await cache.replaceAccount('borrower', [fixture()], date);
      final remote = Completer<List<LoanSnapshot>>();
      final reader = CachedLoanReader('borrower', cache, (_) => remote.future);
      final pending = expectLater(reader.refresh(), throwsStateError);
      await reader.closeSession();
      remote.complete([fixture()]);
      await pending;
      expect(await cache.read('borrower'), isNull);
    },
  );

  test('rejects snapshots for a different account', () async {
    final cache = DriftLoanCache(NativeDatabase.memory());
    addTearDown(cache.close);
    await expectLater(
      cache.replaceAccount('unrelated', [fixture()], date),
      throwsArgumentError,
    );
    expect(await cache.read('unrelated'), isNull);
  });
}
