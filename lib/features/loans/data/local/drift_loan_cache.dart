// Drafted with ChatGPT. Student review and verification required before submission.
import 'dart:convert';

import 'package:drift/drift.dart';

import 'loan_snapshot.dart';

/// Versioned SQL-only Drift database. A single row per loan keeps its terms,
/// schedule and history atomic; receipt material and free-text notes are omitted.
class DriftLoanCache extends GeneratedDatabase {
  DriftLoanCache(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async {
      await customStatement('''
        CREATE TABLE loan_snapshots (
          account_id TEXT NOT NULL, loan_id TEXT NOT NULL, payload TEXT NOT NULL,
          PRIMARY KEY (account_id, loan_id)
        )
      ''');
      await customStatement('''
        CREATE TABLE loan_refreshes (
          account_id TEXT PRIMARY KEY NOT NULL, refreshed_at TEXT NOT NULL
        )
      ''');
    },
  );

  Future<CachedLoans?> read(String uid) => transaction(() async {
    final marker = await customSelect(
      'SELECT refreshed_at FROM loan_refreshes WHERE account_id = ?',
      variables: [Variable(uid)],
    ).getSingleOrNull();
    if (marker == null) return null;
    final rows = await customSelect(
      'SELECT payload FROM loan_snapshots WHERE account_id = ? ORDER BY loan_id',
      variables: [Variable(uid)],
    ).get();
    final snapshots = rows.map(
      (row) => LoanSnapshot.fromJson(
        jsonDecode(row.read<String>('payload')) as Map<String, dynamic>,
      ),
    );
    return CachedLoans(
      List.unmodifiable(snapshots),
      DateTime.parse(marker.read<String>('refreshed_at')),
    );
  });

  /// Input is a complete, successful read for this account. An empty response
  /// replaces stale loans with a known empty snapshot.
  Future<void> replaceAccount(
    String uid,
    List<LoanSnapshot> snapshots,
    DateTime refreshedAt,
  ) async {
    if (uid.isEmpty ||
        snapshots.any((snapshot) => !snapshot.belongsTo(uid)) ||
        snapshots.map((s) => s.loan.id).toSet().length != snapshots.length) {
      throw ArgumentError('Invalid account loan snapshot.');
    }
    await transaction(() async {
      await _deleteLoans(uid);
      for (final snapshot in snapshots) {
        await customStatement('INSERT INTO loan_snapshots VALUES (?, ?, ?)', [
          uid,
          snapshot.loan.id,
          jsonEncode(snapshot.toJson()),
        ]);
      }
      await customStatement(
        'INSERT OR REPLACE INTO loan_refreshes VALUES (?, ?)',
        [uid, refreshedAt.toUtc().toIso8601String()],
      );
    });
  }

  Future<void> clearAccount(String uid) => transaction(() async {
    await _deleteLoans(uid);
    await customStatement('DELETE FROM loan_refreshes WHERE account_id = ?', [
      uid,
    ]);
  });

  Future<void> _deleteLoans(String uid) =>
      customStatement('DELETE FROM loan_snapshots WHERE account_id = ?', [uid]);
}

class CachedLoans {
  const CachedLoans(this.loans, this.refreshedAt);

  final List<LoanSnapshot> loans;
  final DateTime refreshedAt;
}
