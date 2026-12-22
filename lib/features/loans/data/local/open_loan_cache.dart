import 'drift_loan_cache.dart';
import 'open_loan_cache_native.dart'
    if (dart.library.js_interop) 'open_loan_cache_web.dart'
    as platform;

DriftLoanCache openPersistentLoanCache(String databaseName) =>
    DriftLoanCache(platform.openConnection(databaseName));
