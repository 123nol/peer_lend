# Milestone 2 · PeerLend

The Milestone 2 implementation was integrated in [merge commit `b47b697`](https://github.com/123nol/peer_lend/commit/b47b6977a76c98c215cdf3a07ff368c525020b81).

## Done

- The default Flutter app uses Firebase Auth and scoped Firestore reads. One authenticated Node service handles preview, offer, request and repayment commands. Tests cover version checks, concurrent decisions, idempotent retries and loan access.
- Preferences use `shared_preferences`. Home and Loan Detail read loan and repayment snapshots through an account-scoped Drift cache. An offline copy is read-only, and signing out clears that account's cache.
- The repository has a [setup guide](README.md) and first-pass [release](RELEASE.md), [privacy](PRIVACY.md), and [accessibility](ACCESSIBILITY.md) checklists.

## Firebase setup

The group created the shared Firebase Console project `peerlend-project` and published the repository’s [Firestore security rules](firestore.rules) to its cloud database. The merged `main` results under **Verification evidence** used the local Firebase Auth and Firestore emulators with project ID `demo-peer-lend`.

### Optional cloud demo verification

On December 22, 2026, Nolawi used Chrome and the local Node API in WSL with the optional cloud configuration on `feature/m2-cloud-demo`. A fictional lender registered through Firebase Auth and published a 1,000.00 ETB offer at 2.00% annual interest over three months. PeerLend displayed a total repayment of 1,005.00 ETB.

The Firebase Console showed the same offer ID in the `offers` collection of the `(default)` Cloud Firestore database in `peerlend-project`. The document stored `principalMinor: 100000`, `annualRateBps: 200`, `termMonths: 3`, `status: "available"`, and `version: 1`. This check covered account registration, repayment preview, and offer publishing against the shared project.

## Pending

- Individual Milestone 2 AI declarations and any outstanding peer review records.
- Companion Android device checks, signed distribution, a production deployment, and the individual oral checks.
- Receipt photos, reminder delivery, and a live explanation service belong to the final milestone.

## Pull requests

| Merged PR | Author | Assigned primary reviewer | Review evidence |
|---|---|---|---|
| [#9 · Local persistence](https://github.com/123nol/peer_lend/pull/9) | Yonatan Getachew | Sitotaw Ashagre | No comment |
| [#8 · REST preview and offers](https://github.com/123nol/peer_lend/pull/8) | Yonas Ayele | Yonatan Getachew | [Yonatan's comment](https://github.com/123nol/peer_lend/pull/8#issuecomment-7887280123) and [Nolawi's comment](https://github.com/123nol/peer_lend/pull/8#issuecomment-7893566193) |
| [#11 · Firebase Auth and repayments](https://github.com/123nol/peer_lend/pull/11) | Sitotaw Ashagre | Nolawi Assefa | No comment|
| [#10 · Firestore lending and final integration](https://github.com/123nol/peer_lend/pull/10) | Nolawi Assefa | Yonas Ayele | No comment |

Sitotaw was also assigned to review authentication and repayment wiring in #10, and Yonatan was assigned to review offline reads and account cleanup. GitHub showed no formal review submissions on these four PRs when the merges were verified.

Nolawi added the offer-write follow-up in commit `25c3d3b` and guarded against stale preview results in `9bc0d21` on PR #8. The PR remains attributed to Yonas as its author.

## Provisional self-score

| Criterion | Evidence | Group estimate |
|---|---|---|
| Local persistence across restarts | Chrome reopened the read-only loan at the same balance after a browser restart with Firestore unavailable, and sign-out cleared the saved copy. | 2/2 |
| REST and Firebase interfaces and UI states | The combined service uses emulator-authenticated transactions, and the Flutter screens expose loading, retry, empty and cached states. | 2/2 |
| Data-layer and flow tests | Flutter, Node, and emulator suites exercise the primary workflow and failure cases. | 2/2 |
| Setup works on the TA machine | From a fresh clone of `main`, the [README](README.md) setup ran in WSL and Chrome, where a fictional account registered, previewed a repayment total of 1,030 ETB, and published an offer to the Firestore emulator. | 1/1 |
| Individual oral check | Scored by the TA after the individual checks. | TA /3 |

## One change before the final milestone

Add a repeatable Android acceptance run covering the same lending flow with TalkBack and enlarged text.

## Verification evidence

The submission checks ran in a fresh clone of `main` using Flutter 3.47.7 and Dart 3.13.5. The coverage run reused the pinned SQLite native library after its SHA-256 checksum was verified.

```text
$ flutter pub get
Got dependencies!
34 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.

$ flutter analyze --fatal-infos
No issues found!

$ flutter test --coverage
+55: All tests passed!
1662 of 2076 lines covered (80.1%)
```

The Node suite passed 16 tests. The Auth and Firestore emulator suite passed three tests covering offer creation and revision checks, request decisions and loan creation, repayment confirmation, and participant access rules.

The fresh-clone setup check ran on WSL with Flutter 3.47.7, Node 24.24.0, Java 25, and Firebase CLI 16.0.1. Dependency installation and the Drift worker build succeeded. The SQLite browser asset download timed out, so the check used a previously downloaded copy verified against the pinned SHA-256. The compiled Flutter web build ran in Chrome with separate Auth and Firestore emulators on alternate loopback ports, following the [README](README.md) fallback. A fictional account registered through the Auth emulator, saw the expected 1,030 ETB repayment preview through the REST service, and published an offer to the Firestore emulator.

In the earlier integration walkthrough, Chrome displayed the live loan and confirmed balance. After a browser restart with Firestore blocked, the same profile and origin showed the dated Drift snapshot without repayment controls. After explicit sign-out and a new sign-in while Firestore was still unavailable, the saved copy could no longer be opened.

## Final Android production wiring

The Android build defines development and production flavours with separate
application IDs. The development flavour retains the emulators; production
requires the team's registered Android Firebase client, uses the existing
`peerlend-project` and the Render HTTPS endpoint, and disables cleartext
traffic. The README includes the build/verification commands. The release
keystore and actual Firebase client configuration are not committed. Production
signing, physical-device acceptance and the final tag remain to be verified.
