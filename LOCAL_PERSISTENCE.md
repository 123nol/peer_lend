# Local persistence

PeerLend stores preference flags in `shared_preferences` and stores loan snapshots in Drift. The selected account owns the cache key. A successful server read replaces its snapshot in one transaction. A transient transport failure can open the cached copy. Permission failures and malformed data surface as errors. Explicit sign-out clears the account's rows and closes its reader before Firebase ends the session.

Home and Loan Detail show the timestamp of offline data. Loan Detail and Record repayment use the same cached-read state so a direct offline route cannot enable write actions. Only structured loan and repayment data needed for the offline view is cached. Notes, photo content, and credentials are excluded.

See the [README](README.md) for the pinned Chrome assets, setup commands, and restart procedure. The tests in `test/data/loan_cache_test.dart` cover database reopening, account isolation, and sign-out during a refresh. The widget tests cover cached screens and read-only controls.
