// Drafted with ChatGPT. Student review and verification required before submission.
import 'drift_loan_cache.dart';
import 'open_loan_cache_native.dart'
    if (dart.library.js_interop) 'open_loan_cache_web.dart'
    as platform;

DriftLoanCache openPersistentLoanCache() =>
    DriftLoanCache(platform.openConnection());
