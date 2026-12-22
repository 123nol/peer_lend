# Milestone 2 · PeerLend

This record covers the integration candidate. The team has recorded the review comments received and will verify the final merged commit before tagging.

## Done

- The default Flutter app uses Firebase Auth and scoped Firestore reads. One authenticated Node service handles preview, offer, request and repayment commands. Tests cover version checks, concurrent decisions, idempotent retries and loan access.
- Preferences use `shared_preferences`. Home and Loan Detail read loan and repayment snapshots through an account-scoped Drift cache. An offline copy is read-only, and signing out clears that account's cache.
- The repository has a [setup guide](README.md) and first-pass [release](RELEASE.md), [privacy](PRIVACY.md), and [accessibility](ACCESSIBILITY.md) checklists.

## Pending

- Individual Milestone 2 AI declarations and any outstanding peer review records.
- Companion Android device checks, signed distribution, a production deployment, the individual oral checks, and verification on the final `main` commit.
- Receipt photos, reminder delivery, and a live explanation service belong to the final milestone.

## Pull requests

| Member | Authored | Review assignment | Review evidence |
|---|---|---|---|
| Nolawi Assefa | [#10 · Firestore lending](https://github.com/123nol/peer_lend/pull/10) | [#11](https://github.com/123nol/peer_lend/pull/11) | [Comment on #8](https://github.com/123nol/peer_lend/pull/8#issuecomment-7893566193) |
| Sitotaw Ashagre | [#11 · Firebase Auth and repayments](https://github.com/123nol/peer_lend/pull/11) | [#9](https://github.com/123nol/peer_lend/pull/9) | Pending |
| Yonas Ayele | [#8 · REST preview and offers](https://github.com/123nol/peer_lend/pull/8) | [#10](https://github.com/123nol/peer_lend/pull/10) | Pending |
| Yonatan Getachew | [#9 · Local persistence](https://github.com/123nol/peer_lend/pull/9) | [#8](https://github.com/123nol/peer_lend/pull/8) | [Comment on #8](https://github.com/123nol/peer_lend/pull/8#issuecomment-7887280123) |

Nolawi added the offer-write follow-up in commit `25c3d3b` and guarded against stale preview results in `9bc0d21` on PR #8. The PR remains attributed to Yonas as its author.

## Provisional self-score

| Criterion | Evidence | Group estimate |
|---|---|---|
| Local persistence across restarts | Chrome reopened the read-only loan at the same balance after a browser restart with Firestore unavailable, and sign-out cleared the saved copy. | 2/2 |
| REST and Firebase interfaces and UI states | The combined service uses emulator-authenticated transactions, and the Flutter screens expose loading, retry, empty and cached states. | 2/2 |
| Data-layer and flow tests | Flutter, Node, and emulator suites exercise the primary workflow and failure cases. | 2/2 |
| Setup works on the TA machine | The documented setup is verified locally. The TA clean-machine run is pending. | Pending /1 |
| Individual oral check | Scored by the TA after the individual checks. | TA /3 |

## One change before the final milestone

Add a repeatable Android acceptance run covering the same lending flow with TalkBack and enlarged text.

## Verification evidence

The integration was first checked in a new checkout at `607030c`. These results are from PR #10 after syncing with `main` at `7d7eaaa`, using Flutter 3.47.7 and Dart 3.13.5. Verify the merged `main` commit before tagging.

```text
$ flutter pub get
Got dependencies!
34 packages have newer versions incompatible with dependency constraints.

$ flutter analyze --fatal-infos --no-pub
No issues found! (ran in 1.7s)

$ flutter test --no-pub --coverage --reporter expanded
00:14 +55: All tests passed!
1663 of 2076 lines covered (80.1%)
```

The Node suite passed 16 tests. The Auth and Firestore emulator suite passed three tests covering offer creation and revision checks, request decisions and loan creation, repayment confirmation, and participant access rules.

Chrome displayed the live loan and confirmed balance. After a browser restart with Firestore blocked, the same profile and origin showed the dated Drift snapshot without repayment controls. After explicit sign-out and a new sign-in while Firestore was still unavailable, the saved copy could no longer be opened.
