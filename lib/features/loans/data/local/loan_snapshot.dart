// Drafted with ChatGPT. Student review and verification required before submission.
import '../../domain/loan.dart';
import '../../../offers/domain/offer.dart';
import '../../../repayments/domain/repayment.dart';

/// The account's read-only copy of one loan, including schedule and history.
class LoanSnapshot {
  LoanSnapshot(this.loan, Iterable<Repayment> repayments)
    : repayments = List.unmodifiable(repayments) {
    final ids = loan.instalments.map((i) => i.id).toSet();
    if (this.repayments.any(
      (r) =>
          r.loanId != loan.id ||
          !ids.contains(r.instalmentId) ||
          (r.recordedBy != loan.lenderId && r.recordedBy != loan.borrowerId),
    )) {
      throw ArgumentError('Repayment does not belong to this loan schedule.');
    }
  }

  final Loan loan;
  final List<Repayment> repayments;

  bool belongsTo(String uid) => loan.lenderId == uid || loan.borrowerId == uid;

  Map<String, Object?> toJson() => {
    'id': loan.id,
    'request': loan.requestId,
    'lender': loan.lenderId,
    'borrower': loan.borrowerId,
    'principal': loan.termsSnapshot.principalMinor,
    'rate': loan.termsSnapshot.annualRateBps,
    'months': loan.termsSnapshot.termMonths,
    'currency': loan.termsSnapshot.currency,
    'start': loan.startDate.toIso8601String(),
    'schedule': [
      for (final i in loan.instalments)
        {
          'id': i.id,
          'date': i.dueDate.toIso8601String(),
          'amount': i.amountMinor,
        },
    ],
    'repayments': [
      for (final r in repayments)
        {
          'id': r.id,
          'instalment': r.instalmentId,
          'amount': r.amountMinor,
          'actor': r.recordedBy,
          'date': r.recordedAt.toIso8601String(),
          'status': r.status.name,
        },
    ],
  };

  factory LoanSnapshot.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    return LoanSnapshot(
      Loan(
        id: id,
        requestId: json['request'] as String,
        lenderId: json['lender'] as String,
        borrowerId: json['borrower'] as String,
        termsSnapshot: LoanTerms(
          principalMinor: json['principal'] as int,
          annualRateBps: json['rate'] as int,
          termMonths: json['months'] as int,
          currency: json['currency'] as String,
        ),
        startDate: DateTime.parse(json['start'] as String),
        instalments: [
          for (final i
              in (json['schedule'] as List).cast<Map<String, dynamic>>())
            Instalment(
              id: i['id'] as String,
              dueDate: DateTime.parse(i['date'] as String),
              amountMinor: i['amount'] as int,
            ),
        ],
      ),
      [
        for (final r
            in (json['repayments'] as List).cast<Map<String, dynamic>>())
          Repayment(
            id: r['id'] as String,
            loanId: id,
            instalmentId: r['instalment'] as String,
            amountMinor: r['amount'] as int,
            recordedBy: r['actor'] as String,
            recordedAt: DateTime.parse(r['date'] as String),
            status: ConfirmationStatus.values.byName(r['status'] as String),
          ),
      ],
    );
  }
}
