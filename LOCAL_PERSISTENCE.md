# Milestone 2 local persistence: integration handoff

**Yonatan Getachew:** I implemented persistent settings and an account-scoped
loan cache for read-only access when the loan service is offline.

## Integration steps

The demo still uses in-memory loans until the integration branch connects
the cache to the team's REST and Firebase services through these providers.

- In app scope, supply a single `openPersistentLoanCache()` to
  `driftLoanCacheProvider` and close its connection when the app scope is
  disposed. Bind `fetchLoanSnapshotsProvider` to a participant-scoped
  authenticated read of **all** visible loans, with instalments and repayment
  history. Do not substitute a paginated or partial response: a successful
  read replaces the account's full snapshot in one transaction.
- Map only connectivity and transient availability failures to
  `LoanSourceUnavailable`. Leave permission, authentication and invalid-data
  errors distinct. The reader must not show a saved copy for those errors.
- Use `LoanCacheSessions.close(uid)` on explicit sign-out in the Firebase
  integration as well as in the current demo controller. Drop the old session
  provider state. Keep Firebase as the source of truth and connect write
  success to invalidation/refresh of `accountLoanReadProvider(uid)`.
- Home and Loan Detail show a dated notice for cached data. The detail screen
  hides record/confirm actions in that state. The integration still needs
  online-only command guards and to test direct route entry while offline.
- Only structured loan terms, due dates and repayment amounts/status are
  cached. Notes, photos, credentials and auth tokens are not written. Stable
  demo account IDs persist preference flags; temporary demo registrations use
  memory only because their IDs are recycled on restart. To wire Firebase
  preferences, use its durable UID under a separate environment namespace.
  The local simulation consent must not be reused as consent to send data
  to an external provider.
- For a Chrome build with real cache enabled, download [`sqlite3.wasm`](https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-3.5.2/sqlite3.wasm)
  and [`drift_worker.js`](https://github.com/simolus3/drift/releases/download/drift-2.32.0/drift_worker.js)
  to `web/`; save the worker as `drift_worker.dart.js`. Keep these versions
  aligned with the lockfile. Serve WASM as `application/wasm`. Use the same local port when
  reopening the app; a different browser origin gets separate storage.

## Verification to repeat after integration

Run `flutter pub get`, `flutter analyze --fatal-infos` and
`flutter test --coverage` using Flutter 3.47.7 in a fresh clone. In the
integrated app with fictional data: sign in, load a loan, reload on the same
origin after disabling the remote service, and confirm the saved copy and
read-only controls. Then sign out and sign into a different account; the old
loan should not appear. Record actual results in the group milestone notes.

## Checks on this branch

On Flutter 3.47.7: dependency resolution succeeded; analyzer reported no
issues; all 41 tests passed with 1,293 of 1,416 instrumented lines covered
(91.3%). The new tests cover reopening a real SQLite file, account isolation,
offline fallback, sign-out/late-refresh races, durable preference adapter
reads, and read-only cached screens. The browser restart scenario with the
team's Firebase build and the signed Android build were not verified.
