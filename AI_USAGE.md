# AI usage disclosure

**Milestone 1 draft, 27 November 2026.** This disclosure records the minimal AI assistance used during the proposal, review, and follow-up work on PR #1.

## Tools used

| Tool | Version / model | Used for |
|---|---|---|
| OpenAI Codex | Sol 6.2 | Brief sanity checks on milestone and Riverpod requirements, reviewing PR #1 and PR #5 for edge cases, and light proofreading of documentation updates. |

## What was reviewed or checked

| File / function | Member | AI-use level | What the tool suggested | What we changed | How we verified it |
|---|---|---|---|---|---|
| Offer Detail and offer routing in [PR #5](https://github.com/123nol/peer_lend/pull/5) | Nolawi Assefa | 1 · Minimal assistance | Flagged the unresolved Requests import and the missing navigation routes for Offers during a quick review check. | Deferred the Requests and Explanations buttons and wired the browse, detail, create, and edit routes directly. | Reproduced the analyzer errors on the original PR snapshot. After the fixes, the analyzer reported no issues and all seven widget tests passed. |

## Which tasks did we do without an assistant?

- Selected the project concept, wrote the proposal, and defined the group's roles, screen list, and milestone scope.
- Designed the code skeleton and implemented the features.
- Reported the due-today display issue in the PR, describing the midnight comparison and proposing coverage for yesterday, today, and tomorrow.
- Ran the analyzer and the standard Flutter test suite locally after the patch and supplied the terminal output as evidence for `MILESTONE.md`.

## Issues caught during review

- While checking the overdue-date fix, running `build_runner` with a file filter for `loan.freezed.dart` regenerated the loan model and also removed five unrelated `.freezed.dart` files in that checkout. The Git diff exposed the deletions; the five files were restored from Git, the regenerated loan model was kept, and verification passed with no analyzer issues and all 32 tests passing at that stage.

## Individual declaration

Each member confirms they wrote or reviewed the files listed below, can explain them in the oral check, and answers the personal-data declaration in their own row.

| Name | I wrote or reviewed and can explain these files | I entered no passwords, keys or personal data into an AI tool (yes / no) | Signature |
|---|---|---|---|
| Nolawi Assefa | Requests and loans in `lib/features/requests/` and `lib/features/loans/`, including the overdue-date fix, plus `test/providers/request_loan_workflow_test.dart`. | no | Nolawi Assefa |
| Sitotaw Ashagre | App startup, routing, theme, shared widgets and demo state in `lib/main.dart` and `lib/core/`, authentication in `lib/features/auth/`, and the startup and navigation tests in `test/widget_test.dart` and `test/navigation/`. | no | Sitotaw Ashagre |
| Yonas Ayele | Offer screens, controller, models, repository and repayment calculator in `lib/features/offers/`, plus repayment records and their repository in `lib/features/repayments/domain/` and `lib/features/repayments/data/`. | no | Yonas Ayele |
| Yonatan Getachew | Settings and simulated explanations in `lib/features/settings/` and `lib/features/explanations/`, the repayment form and controller in `lib/features/repayments/presentation/`, and the domain tests in `test/domain/repayment_calculator_test.dart`. | no | Yonatan Getachew |

**Date signed:** 11/27/2026

## Milestone 2 · Integration disclosure

| Tool | Version / model | Used for |
|---|---|---|
| OpenAI Codex | Codex | Light sanity checks on our team-authored work split, PR review notes, and edge-case checks during integration. |

### Where minimal assistance was used

| File / function | Member requesting assistance | AI-use level | What the tool suggested and how it was checked |
|---|---|---|---|
| Milestone 2 team work split and Nolawi’s implementation plan | Nolawi Assefa | 1 · Minimal assistance | Reviewed our drafted work split across local persistence, REST and offers, Firebase Auth and repayments, and Firestore and integration for dependency ordering across PRs. The team finalized the assignments, reviewers, and implementation plans against the course brief and existing app. |
| [`ee60b55` · Local persistence and offline loan reads](https://github.com/123nol/peer_lend/commit/ee60b55199cd92054035e8335085404146d270be) | Yonatan Getachew | 1 · Minimal assistance | Used briefly to sanity-check the account-scoped Drift cache structure and edge cases. Implemented the cache, read-only offline loan views, sign-out cleanup, persistent preferences, `LOCAL_PERSISTENCE.md` notes, and tests directly. Commit notes report a clean analyzer and 41 passing Flutter tests. |

### Which tasks did we do without an assistant?

- Selected PeerLend, wrote the proposal, submitted the four source PRs, resolved integration conflicts, and handled the Firestore rules, shared API wiring, and local/browser verification.

### Issues caught during review

- The first integration edit had a malformed named-parameter signature in the request action helper, which Flutter analysis caught and we corrected before rerunning the suite.
- The Firestore rules test initially depended on a compatibility namespace that failed with the locked Firebase JS package; updated to use emulator-issued tokens with the Firestore REST interface while keeping the participant and write-denial assertions.
- Chrome exposed a mismatch between the downloaded Drift worker and the SQLite WASM binary, addressed by adding a worker entry point built from the project's locked packages and repeating the offline browser checks.

### Milestone 2 individual declarations

| Name | Area to verify before declaring | Personal-data declaration (yes / no) | Signature |
|---|---|---|---|
| Nolawi Assefa | Firestore rules, request and loan transactions, offer follow-up, shared service and final integration | yes | Nolawi Assefa |
| Sitotaw Ashagre | Firebase Auth and repayment validation | yes | Sitotaw Ashagre |
| Yonas Ayele | Node preview and Flutter preview mapping | yes | Yonas Ayele |
| Yonatan Getachew | Account-scoped Drift cache and persistent preferences | yes | Yonatan Getachew |

**Milestone 2 date signed:** 12/22/2026

## Final submission

| Tool | Member requesting assistance | AI-use level | What the tool produced and how it was checked |
|---|---|---|---|
| OpenAI Codex | Nolawi Assefa | 1 · Minimal assistance | Used briefly to sanity-check edge-case test ideas for [Firebase Auth tests](test/data/firebase_auth_repository_test.dart), [Firestore read tests](test/data/firestore_lending_reads_test.dart), and [HTTP repayment preview tests](test/data/http_repayment_preview_repository_test.dart) using fictional fixtures. Declared the existing FlutterFire platform interface as a direct dev dependency in `pubspec.yaml` and `pubspec.lock`. Verified on Flutter 3.47.7 with a clean analyzer run and 68 passing tests at 86.2% line coverage. |

Initial Firestore test doubles implemented SDK types marked sealed, which the analyzer flagged; moved those doubles to the FlutterFire platform interface and reran the full suite. The Auth test reads the session stream with a stream iterator after its initial matcher failed on the nullable session event.

### Final S6 reminder contribution

| Tool | Member requesting assistance | AI-use level | What the tool produced and how it was checked |
|---|---|---|---|
| OpenAI Codex | Yonatan Getachew | 1 · Minimal assistance | Used briefly to sanity-check Android notification receiver boilerplate and edge-case test ideas. Implemented the notification channel/receiver, account-scoped reminder reconciliation, Settings permission/fallback UI, and unit/widget tests directly against existing loan and session models, ensuring no sensitive loan data is exposed in notification payloads or local scheduling records. |
| OpenAI Codex / Dot | Yonatan Getachew | 1 · Minimal assistance | Used for light structural suggestions while writing `DECISIONS.md`, `USER_TEST.md`, and the README feature, architecture, and privacy updates from our merged code and hosted verification. Kept provider failure handling, physical Android checks, and human user testing marked as pending. |

#### Implementation & CI Notes
* **PR #17 (Run 1):** Caught formatting differences in handwritten Dart files before analysis. Ran Dart `3.13.5` formatting on the affected files and committed the update.
* **PR #17 (Run 2):** Passed formatting, static analysis, and 100 tests, but one new widget test failed because it attempted to tap an off-screen demo login shortcut before reaching Settings. Updated the test fixture to sign in directly and navigate via `app_router` to match the existing navigation test pattern while preserving the permission switch and fallback assertions.
* **Follow-up Run (`52705689814` at `b101e18`):** Passed static analysis, all 101 Flutter unit and widget tests (including the updated permission-denial test), 88.9% handwritten line coverage, browser integration, and backend/rules checks. Physical Android device verification remains pending.

#### Files Added or Modified
* `android/app/src/main/AndroidManifest.xml`
* `android/app/src/main/kotlin/com/example/peer_lend/MainActivity.kt`
* `android/app/src/main/kotlin/com/example/peer_lend/ReminderReceiver.kt`
* `lib/core/router/app_router.dart`
* `lib/features/auth/presentation/auth_controller.dart`
* `lib/features/reminders/data/device_reminder_service.dart`
* `lib/features/reminders/domain/repayment_reminders.dart`
* `lib/features/reminders/presentation/reminder_status_provider.dart`
* `lib/features/settings/presentation/settings_screen.dart`
* `test/providers/repayment_reminders_test.dart`
* `test/widgets/reminder_settings_test.dart`
