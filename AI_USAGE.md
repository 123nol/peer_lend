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
| OpenAI Codex | Codex | Drafted and verified the Firestore request and loan work, reviewed the four PRs, resolved integration conflicts, and implemented and tested the shared app and API wiring. |

### What was generated and where

| File / function | Member requesting assistance | AI-use level | What the tool produced and how it was checked |
|---|---|---|---|
| `firestore.rules`, `firestore.indexes.json`, `server/lending/`, lending document decoders in `lib/features/{offers,requests,loans}/data/`, and `test/domain/lending_document_test.dart` | Nolawi Assefa | 3 · Draft and verify | Added transaction commands, role-scoped Firestore access and document decoders. Checked concurrent approval, retry behavior, access rules, and calendar due dates. |
| `server/offers/`, `lib/core/data/authenticated_api.dart`, `lib/features/offers/data/http_offer_commands.dart`, `test/data/http_offer_commands_test.dart`, `lib/features/offers/presentation/offer_form_screen.dart`, `test/repayment_preview_test.dart` | Nolawi Assefa | 3 · Draft and verify | Added the follow-up commit to Yonas's PR for persistent publish and edit. Verified account identity, operation retries, revision checks, HTTP mapping, and discarding preview results when the offer terms change during loading. |
| `server/index.js`, `server/package*.json`, `server/.gitignore`, `server/repayments/`, `server/integration.emulator.test.js`, `firebase.json` | Nolawi Assefa | 3 · Draft and verify | Combined preview and lending commands behind one service and added a test covering the entire REST lifecycle using real emulator identities. Verified with the Node and emulator suites. |
| `lib/main*.dart`, `lib/core/{data/firestore_lending_reads.dart,providers/lending_providers.dart,widgets/service_feedback.dart}`, changed screens and providers in Auth, Explanations, Loans, Offers, Repayments, Requests and Settings, `web/drift_worker.dart`, and `pubspec.*` | Nolawi Assefa | 3 · Draft and verify | Connected the screens to authenticated reads and commands, handled async states, and wired account-scoped cache refresh and cleanup. Checked analyzer, coverage tests and the web build. |
| `README.md`, `MILESTONE.md`, `AI_USAGE.md`, `LOCAL_PERSISTENCE.md`, `docs/firebase-auth-repayments.md`, `RELEASE.md`, `PRIVACY.md`, `ACCESSIBILITY.md`, `.gitignore` | Nolawi Assefa | 3 · Draft and verify | Drafted the setup, evidence and first-pass checklists using the code, test results, and course templates. The group still needs to confirm its declarations and review links. |

### Which tasks did we do without an assistant first?

The group selected PeerLend, wrote the proposal, and submitted the four source PRs. Each member should add any work they completed independently before asking for assistance.

### Problems found in AI output

- The first integration edit used a malformed named-parameter signature in the request action helper. Flutter analysis caught the syntax error. Codex corrected the signature and reran analysis and the suite.
- The Firestore rules test initially depended on a compatibility namespace that failed with the locked Firebase JS package. Codex used emulator-issued tokens with the Firestore REST interface and kept the participant and write-denial assertions.

- Chrome exposed a mismatch between the downloaded Drift worker and the SQLite WASM binary. Codex added a worker entry point built from the project's locked packages, then repeated the offline browser checks.

### Milestone 2 individual declarations

Each member completes their own row and signs it after reviewing the work. The Milestone 1 declarations above apply to that milestone.

| Name | Area to verify before declaring | Personal-data declaration (yes / no) | Signature |
|---|---|---|---|
| Nolawi Assefa | Firestore rules, request and loan transactions, offer follow-up, shared service and final integration | Pending | Pending |
| Sitotaw Ashagre | Firebase Auth and repayment validation | Pending | Pending |
| Yonas Ayele | Node preview and Flutter preview mapping | Pending | Pending |
| Yonatan Getachew | Account-scoped Drift cache and persistent preferences | Pending | Pending |

Milestone 2 date signed: pending.
