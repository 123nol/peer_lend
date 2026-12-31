# PeerLend post-submission data-state audit

Date: 31 December 2026 (EAT). Baseline: the unchanged submission `final` commit [18e46f0](https://github.com/123nol/peer_lend/commit/18e46f06e0b035ec96f2422f5806c7e06bc0b642). The observations below distinguish source inspection and fake-backed Flutter widget tests from physical-device or deployed-service checks. The changes in this follow-up are **not** part of the submitted tag. The code candidate is [7cabca4](https://github.com/123nol/peer_lend/commit/7cabca4f1f81322276a1720b82dc2ab77ca8a67c).

## Screen inventory

The audit follows the routes in [app_router.dart](lib/core/router/app_router.dart) and the normal provider paths in [lending_providers.dart](lib/core/providers/lending_providers.dart). For a single record, "empty" means unavailable/missing; an empty collection is a successful read, not an error.

| Screen / route | Data source | Loading | Error | Empty / missing | Widget-test evidence |
|---|---|---|---|---|---|
| Home | Account-scoped LoanRead (Firestore via Drift cache), scoped request stream | Loan spinner; open-request loading label | Loan error/retry or dated cached copy; open-request retry label | Fresh-start/empty history; actual zero open requests only after data | [Cached loan views](test/navigation/cached_loan_views_test.dart), [remote states](test/navigation/remote_lending_states_test.dart) |
| Offers | Scoped Firestore offers stream | Spinner | Could not load offers + retry | No matching offers | Remote states |
| Offer Detail | Individual visible offer stream | Spinner | Could not load offer + retry | Record unavailable | Remote states |
| Edit Offer | Individual visible offer stream, only owner's available offer is editable | Spinner | Could not load offer + retry | Record unavailable for missing/ineligible offer | Remote states (new four-state route test) |
| Explanation | Individual offer stream; optional consent-gated authenticated REST explanation | Offer spinner; explanation spinner after consent | Offer error + retry; explanation failure gives local deterministic fallback or retry | Record unavailable; consent-off state intentionally avoids external request | Remote states (new four-state route test), [explanation widget](test/data/explanation_test.dart) |
| Requests | Scoped request stream; linked loan record from account-scoped LoanRead | Requests spinner; linked-loan spinner for confirmed request | Request error + retry; linked-loan error + retry | No requests yet; confirmed loan unavailable + refresh | Remote states |
| Loan Detail | Account-scoped LoanRead including repayments | Spinner | Loan error/retry or dated cached copy; stale copy blocks changes | Record unavailable; no repayments recorded yet | Cached loan views; [repayment form](test/navigation/repayment_form_test.dart) |
| Record Repayment | Account-scoped LoanRead plus unsaved draft | Spinner | Loan load error + retry; write error preserves draft | Record unavailable; no eligible instalments | Cached loan views; repayment form |
| Create Offer | Input-driven authenticated REST preview/save | Loading preview / pending action | Invalid fields, preview error/retry and command error | No collection to load; blank input form is initial state | [Preview tests](test/repayment_preview_test.dart), [navigation](test/navigation/app_navigation_test.dart) |
| Settings | Synchronously read account preferences; asynchronous reminder coordinator | Waiting for current loan schedule, preference write pending | Permission denied, unavailable device, save failure feedback | Off or empty reminder schedule; no remote collection | [Reminder Settings](test/widgets/reminder_settings_test.dart), [reminder provider](test/providers/repayment_reminders_test.dart); source inspection |
| Session check/Auth | Firebase Auth session stream and commands | Restoring session / submission pending | Restore error + retry, auth error feedback | Anonymous session redirects to sign-in | [Session navigation](test/navigation/firebase_session_navigation_test.dart) covers restoration, anonymous session, and a new injected restore failure with retry and protected-link recovery; [auth adapter](test/data/firebase_auth_repository_test.dart) failure tests |

## Focused regressions and evidence

1. **Home falsely reported zero requests during a pending/failed read.** The prior widget coerced missing values to an empty list. Show loan data independently and explicitly distinguish loading, error/retry and a successful empty request list.
2. **A confirmed request silently disabled loan navigation when its linked loan was loading, unavailable or failed.** Show a loading indicator, error/retry or missing-record refresh instead; a valid linked loan still opens normally.

New route regression tests cover both conditions, including fake retry callback invocation. Against the original source (both UI edits temporarily reverted), both tests failed: no Home loading label and no Requests linked-loan spinner. Restoring the fixes, the targeted suite passed. The edit/Explanation tests now exercise loading, data, missing and error in the real app router with fake streams. Repository tests additionally verify stale offer HTTP 409 is not success and malformed stored preferences cannot enable consent.

Verification on the isolated follow-up copy using Flutter 3.47.7 and Dart 3.13.5, with pinned dependencies already cached:

```text
$ flutter pub get --offline
Got dependencies!
$ flutter test --no-pub --reporter expanded test/navigation/remote_lending_states_test.dart test/data/http_offer_commands_test.dart test/data/local_preferences_test.dart
+11: All tests passed!
$ flutter analyze --fatal-infos --no-pub
No issues found!
```

The initial harness run introduced an extra spinner into three existing route tests by overriding the loan-book provider globally; scoping that fake to the two tests that actually exercise linked-loan states corrected the harness. These are widget/service-fixture results, not human observations. See [MILESTONE.md](MILESTONE.md) for the full-suite run and exact follow-up CI evidence.

## Rubric bounds

Primary data-loading lending screens now have explicit loading/error/empty handling, with regression coverage for the two additional dependent reads. The data/back-end rubric should also confirm the other conjunctive conditions (restart persistence, REST/Firebase interfaces, key audit, rules tests) before selecting a level. A claim of top Testing level is separate: the submitted browser integration covers S1–S5. The follow-up adds S6–S8 fixture-driven integration scenarios and all eight passed in the temporary Flutter host harness; actual hosted Chrome integration subsequently passed on `4397415` in [PR #20 CI run 52857077056](https://github.com/123nol/peer_lend/actions/runs/52857077056). All three jobs succeeded. The submitted final-tag run remains separate. They do not establish production integration or native device acceptance. The focused repository failures above do not by themselves prove an exhaustive failure-path check for every adapter. Do not infer signed-device results, hosted AI success, or human user-test observations from this audit.

## Testing rubric inventory after PR CI

The [pinned course rubric](https://github.com/betsegawlemma/mobile-application-development-course/blob/0411da7d6351911160067986c304b4c96529521f/project/rubric.md) is conjunctive. The following is a source/test inventory, not a new test run or a claim about the original tagged source.

| Condition | Candidate evidence | Assessment |
|---|---|---|
| Fake-backed repository tests with failures | Firebase Auth: invalid credentials and session-token race; Firestore lending reads: denied offer and loan-source outage; HTTP offer, request and repayment commands: 409, invalid response or authentication/transport errors; HTTP preview: unsuccessful status, malformed response, network and timeout; cached loan reader: fake transport and access failures, account isolation; local preferences: mocked SharedPreferences, malformed data fails closed; explanation: MockClient failure, malformed text and timeout; reminders: fake scheduling failure and denial; private receipt: memory store, sign-out, stale/in-flight write protection and fake camera failures. See the corresponding files under [test/data](test/data), [test/providers](test/providers) and [repayment form tests](test/navigation/repayment_form_test.dart). | Broad failure coverage verified. A rejected durable preference write and separate receipt-storage I/O failure are not directly exercised by these tests. An error emitted after a successful Firestore request-list snapshot is also not directly tested at the adapter (widget stream errors are tested). These are concrete depth gaps, not automatically three missing rubric features. |
| Four widget states per data-loading screen | Eight lending routes have explicit loading/data/empty-or-missing/error checks in cached_loan_views_test.dart and remote_lending_states_test.dart, with separate dependent reads on Home and Requests. Auth restoration has waiting, signed-in, anonymous and error/retry tests; Create Offer is input-driven and has preview/error tests. Settings reads preferences synchronously, with tests for permission-denied and toggle-off and coordinator tests for scheduling. | Primary read-route requirement supported. An exhaustive widget test of the Settings reminder waiting/scheduled/unavailable branches and rejected preference-save feedback is not recorded. |
| One integration test per main story | [S1–S8 integration suite](integration_test/lending_journey_test.dart) passed in actual Chrome CI on 4397415, including denied reminder permission, private receipt plus sign-out, and mocked AI consent/fallback. | Fixture story test per story present. The granted reminder scheduling/cancellation path is exercised by provider tests, not by the Settings browser story. No native notification delivery or successful real hosted AI response is inferred. |
| At least 60% line coverage | 2,237/2,556 lines (87.5%) excluding generated code in PR CI; 86.9% at final tag. | Met. |
| Green final-tag CI | [Submitted run 52847457702](https://github.com/123nol/peer_lend/actions/runs/52847457702) on 18e46f0; [supplemental run 52857077056](https://github.com/123nol/peer_lend/actions/runs/52857077056) on 4397415. | Both runs green; they are different source revisions. |

Testing Level 2 was a conservative pre-CI planning value, not a claim that tests only cover half of the features or that the final tag failed. Level 3 or 4 needs a confirmed interpretation of complete repository/screen coverage and acceptance of supplemental work; no historical submission score is changed here.
