// Drafted with ChatGPT. Student review and verification required before submission.
import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';

QueryExecutor openConnection() => DatabaseConnection.delayed(() async {
  final result = await WasmDatabase.open(
    databaseName: 'peer_lend_loans',
    sqlite3Uri: Uri.parse('sqlite3.wasm'),
    driftWorkerUri: Uri.parse('drift_worker.dart.js'),
  );
  if (result.chosenImplementation == WasmStorageImplementation.inMemory ||
      result.chosenImplementation ==
          WasmStorageImplementation.unsafeIndexedDb) {
    await result.resolvedExecutor.close();
    throw StateError(
      'This browser does not provide a safe persistent storage mode.',
    );
  }
  return result.resolvedExecutor;
}());
