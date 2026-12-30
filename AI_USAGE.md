# AI usage disclosure

**Milestone 1 draft, 27 November 2026.** This disclosure records the AI use documented in the proposal and during the review and follow-up work on PR #1.

## Tools used

| Tool | Version / model | Used for |
|---|---|---|
|  |
| OpenAI Codex | Sol 6.2 | Explained the milestone and Riverpod requirements, reviewed PR #1, diagnosed and patched the instalment due-date issue, ran verification checks, and drafted updates to the milestone and AI disclosure. |

## What was generated and where

| File / function | Member | AI-use level | What the tool produced | What we changed | How we verified it |
|---|---|---|---|---|---|
| Offer Detail and offer routing in [PR #5](https://github.com/123nol/peer_lend/pull/5) | Nolawi Assefa | 2 (Review) | Codex identified the unresolved Requests import and the missing navigation routes for Offers. | The follow-up deferred the Requests and Explanations buttons and wired the browse, detail, create, and edit routes. | Reproduced the analyzer errors on the original PR snapshot. After the fixes, the analyzer reported no issues and all seven widget tests passed. |



## Which tasks did we do without an assistant first?

- The group  The submitted proposal records the group's roles, screen list, and milestone scope.

- Reported the due-today display issue in the PR. The comment described the midnight comparison and proposed coverage for yesterday, today, and tomorrow.
- Ran the analyzer and the standard Flutter test suite locally after the patch and supplied the terminal output as evidence for `MILESTONE.md`.
- Code skeleton design. 

## Problems found in AI output

- While patching the overdue-date issue, Codex ran `build_runner` with a file filter for `loan.freezed.dart`. The command regenerated the loan model and also removed five unrelated `.freezed.dart` files in that checkout. The analyzer failed because the source models still referenced those files. The Git diff exposed the deletions. Codex restored the five files from Git, kept the regenerated loan model, and reran verification. The analyzer reported no issues and all 32 tests passed at that stage.

## Individual declaration

The file lists below are draft review areas for each member to check before signing. Each member answers the personal-data declaration in their own row. The course oral check can draw from code outside a member’s list.

| Name | I wrote or reviewed and can explain these files | I entered no passwords, keys or personal data into an AI tool (yes / no) | Signature |
|---|---|---|---|
| Nolawi Assefa | Requests and loans in `lib/features/requests/` and `lib/features/loans/`, including the overdue-date fix, plus `test/providers/request_loan_workflow_test.dart`. |no |Nolawi Assefa |
| Sitotaw Ashagre | App startup, routing, theme, shared widgets and demo state in `lib/main.dart` and `lib/core/`, authentication in `lib/features/auth/`, and the startup and navigation tests in `test/widget_test.dart` and `test/navigation/`. |no |Sitotaw Ashagre |
| Yonas Ayele | Offer screens, controller, models, repository and repayment calculator in `lib/features/offers/`, plus repayment records and their repository in `lib/features/repayments/domain/` and `lib/features/repayments/data/`. |no |Yonas Ayele |
| Yonatan Getachew | Settings and simulated explanations in `lib/features/settings/` and `lib/features/explanations/`, the repayment form and controller in `lib/features/repayments/presentation/`, and the domain tests in `test/domain/repayment_calculator_test.dart`. |no | Yonatan Getachew |

**Date signed** 11/27/2026

## Milestone 2 · Integration disclosure

| Tool | Version / model | Used for |
|---|---|---|
| OpenAI Codex | Codex | Drafted the Milestone 2 work split and drafting implementation plan. Drafted and verified the Firestore request and loan work, reviewed the four PRs, resolved integration conflicts, and implemented and tested the shared app and API wiring. |

### What was generated and where

| File / function | Member requesting assistance | AI-use level | What the tool produced and how it was checked |
|---|---|---|---|
| Milestone 2 team work split and Nolawi’s implementation plan | Nolawi Assefa | 3 · Draft and verify | Drafted a work split across local persistence, REST and offers, Firebase Auth and repayments, and Firestore and integration. The team plan gives each member one PR, names the reviewers, and orders the merges around shared dependencies. Nolawi’s plan maps the request-to-loan workflow, Firestore rules, shared API wiring, and verification steps. Compared the plans with the course brief and the existing app. |
| [`ee60b55` · Local persistence and offline loan reads](https://github.com/123nol/peer_lend/commit/ee60b55199cd92054035e8335085404146d270be) | Yonatan Getachew | 3 · Draft and verify | Codex drafted the account-scoped Drift cache, read-only offline loan views, sign-out cleanup, and persistent preferences. The commit also adds setup notes in `LOCAL_PERSISTENCE.md` and tests for reopening the database, account isolation, cache cleanup, and offline screens. The commit notes report a clean analyzer and 41 passing Flutter tests. |

### Which tasks did we do without an assistant first?

The group selected PeerLend, wrote the proposal, and submitted the four source PRs. 

### Problems found in AI output

- The first integration edit used a malformed named-parameter signature in the request action helper. Flutter analysis caught the syntax error. Codex corrected the signature and reran analysis and the suite.
- The Firestore rules test initially depended on a compatibility namespace that failed with the locked Firebase JS package. Codex used emulator-issued tokens with the Firestore REST interface and kept the participant and write-denial assertions.

- Chrome exposed a mismatch between the downloaded Drift worker and the SQLite WASM binary. Codex added a worker entry point built from the project's locked packages, then repeated the offline browser checks.

### Milestone 2 individual declarations



| Name | Area to verify before declaring | Personal-data declaration (yes / no) | Signature |
|---|---|---|---|
| Nolawi Assefa | Firestore rules, request and loan transactions, offer follow-up, shared service and final integration | yes| Nolawi Assefa|
| Sitotaw Ashagre | Firebase Auth and repayment validation |yes  |  Sitotaw Ashagre |
| Yonas Ayele | Node preview and Flutter preview mapping | yes | Yonas Ayele |
| Yonatan Getachew | Account-scoped Drift cache and persistent preferences | yes | Yonatan Getachew |

Milestone 2 date signed: 12/22/2026

## Final submission

| Tool | Member requesting assistance | AI-use level | What the tool produced and how it was checked |
|---|---|---|---|
| OpenAI Codex | Nolawi Assefa | 3 · Draft and verify | Drafted the [Firebase Auth tests](test/data/firebase_auth_repository_test.dart), [Firestore read tests](test/data/firestore_lending_reads_test.dart), and [HTTP repayment preview tests](test/data/http_repayment_preview_repository_test.dart) using fictional fixtures. Declared the existing FlutterFire platform interface as a direct development dependency in `pubspec.yaml` and `pubspec.lock`. Verified the tests on Flutter 3.47.7 with a clean analyzer run and 68 passing tests at 86.2% line coverage. |

The initial Firestore test doubles implemented SDK types marked sealed, which the analyzer flagged. Codex moved those doubles to the FlutterFire platform interface and reran the full suite. The Auth test now reads the session stream with a stream iterator after its initial matcher failed on the nullable session event.

### Final S6 reminder contribution

| Tool | Member requesting assistance | AI-use level | What the tool produced and how it was checked |
|---|---|---|---|
| OpenAI Codex | Yonatan Getachew | 3 · Draft and verify | Drafted the Android local-notification channel/receiver, account-scoped reminder reconciliation, Settings permission/fallback, and scheduling/permission/unit and widget tests. Reviewed the existing loan and session models and kept sensitive loan data out of notification content and device scheduling records. CI results and physical Android checks will be recorded separately; no device run is claimed here. |

| OpenAI Codex / Dot | Yonatan Getachew | 3 · Draft and verify | Drafted `DECISIONS.md`, pending `USER_TEST.md` protocol, README feature/architecture/evidence sections, and privacy/release updates using the merged code, rubric and actual hosted verification. Kept provider failure, physical device checks and human user testing as pending rather than inventing evidence. Yonatan must review the retained work and complete the real evidence. |

The first PR #17 CI run caught handwritten Dart formatting differences before analysis. Ran Dart 3.13.5 formatting on the affected files and committed the result. A fresh CI run is needed for analysis, tests and native build evidence.

The second PR #17 CI run passed formatting, analysis and 100 tests, but one new widget test attempted to tap an off-screen demo login shortcut and consequently found no Settings screen. The corrected test signs in its fixture and navigates to Settings using the same router pattern as the existing navigation suite; the permission switch and fallback assertions remain. Retesting is pending. Substantial AI-assisted additions are marked in source; student review/individual explanation remains their responsibility.

Files drafted or changed for S6: `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/kotlin/com/example/peer_lend/MainActivity.kt`, `android/app/src/main/kotlin/com/example/peer_lend/ReminderReceiver.kt`, `lib/core/router/app_router.dart`, `lib/features/auth/presentation/auth_controller.dart`, `lib/features/reminders/data/device_reminder_service.dart`, `lib/features/reminders/domain/repayment_reminders.dart`, `lib/features/reminders/presentation/reminder_status_provider.dart`, `lib/features/settings/presentation/settings_screen.dart`, `test/providers/repayment_reminders_test.dart`, `test/widgets/reminder_settings_test.dart`.

Follow-up Actions run 52705689814 at b101e18 passed analyzer, all 101 Flutter unit/widget tests including the corrected permission-denial test, 88.9% handwritten line coverage, browser integration and backend/rules checks. This is CI evidence, not a personal device run or a substitute for Yonatan's own review.
