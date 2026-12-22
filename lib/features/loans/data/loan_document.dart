import '../../offers/data/loan_terms_document.dart';
import '../domain/loan.dart';

/// The Firestore adapter converts its timestamp to [DateTime] before decoding.
Loan decodeLoanDocument(String id, Map<String, dynamic> data) {
  final instalments = (data['instalments'] as List<dynamic>).map((value) {
    final instalment = value as Map<String, dynamic>;
    return Instalment(
      id: instalment['id'] as String,
      dueDate: _localCalendarDay(instalment['dueDate'] as String),
      amountMinor: instalment['amountMinor'] as int,
    );
  });
  return Loan(
    id: id,
    requestId: data['requestId'] as String,
    lenderId: data['lenderId'] as String,
    borrowerId: data['borrowerId'] as String,
    termsSnapshot: decodeLoanTerms(data['termsSnapshot']),
    startDate: data['startDate'] as DateTime,
    instalments: instalments.toList(),
  );
}

DateTime _localCalendarDay(String value) {
  final date = DateTime.tryParse(value);
  if (date == null || date.toIso8601String().split('T').first != value) {
    throw const FormatException('Invalid instalment due date');
  }
  return DateTime(date.year, date.month, date.day);
}
