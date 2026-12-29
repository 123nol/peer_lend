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
| OpenAI Codex | Yonas Ayele Tola | 1 · Explain only | Used for deployment advice only (Render web service configuration, environment setup, and hosted verification guidance) for branch `feature/production-api-explanations`. All backend, AI explanation, Flutter client, test, and documentation changes were written by Yonas without code generation. Verified locally with `npm --prefix server test` (26/26 passing on Node v24.18.0); see Verification below. |

The initial Firestore test doubles implemented SDK types marked sealed, which the analyzer flagged. Codex moved those doubles to the FlutterFire platform interface and reran the full suite. The Auth test now reads the session stream with a stream iterator after its initial matcher failed on the nullable session event.

### Verification (production API and explanations)

- **Node unit tests (`npm --prefix server test`, Node v24.18.0):** 26/26 passed (0 failed, 0 skipped), including 4 tests in `server/production.test.js` and 6 tests in `server/explanations.test.js` covering native-only production config, Auth/Firestore startup probes, consent/field validation, minimal payload sent to the model, HTTPS-only provider config, rounding/interest separation, reversed-claim rejection, and fallback handling.
- **Flutter and emulator checks:** `flutter analyze --fatal-infos`, `flutter test --coverage`, and `bash tool/run_backend_integration.sh` were not re-run in this documentation-update environment (`flutter` is not installed here). Confirm green results locally or in CI for commit `18207c7` before submission.
- **Hosted verification:** Earlier public HTTPS checks on the previous Render deployment (`c329ad5`, December 29, 2026) returned 200 for `/health` (1.71s), 200 for `/repayment-preview` (`totalMinor: 103000`, `installmentsMinor: [34333, 34333, 34334]`), 400 for zero months, and 401 for unauthenticated `POST /offers`. Re-verification on commit `18207c7` and Yonatan's authenticated hosted AI test (`node tool/verify_render.js --create-fixtures --consent`) are **pending**; see [`AI_FEATURE.md`](AI_FEATURE.md).

### Tasks done without an assistant / credentials kept out of AI

- Implemented all backend, AI explanation, Flutter client, test, and documentation changes on branch `feature/production-api-explanations` (commits `e597fb1`, `c329ad5`, and `18207c7`):
  - Production startup, env/secret-path checks, no-Origin enforcement, and Auth/Firestore startup probes in [`server/production.js`](server/production.js), [`server/index.js`](server/index.js), [`server/package.json`](server/package.json), [`server/.gitignore`](server/.gitignore), and [`server/production.test.js`](server/production.test.js).
  - Consent-gated `POST /explanations` with calculator-grounded sentence pairs, HTTPS-only provider config, 7-second timeout, and generic 503 fallback in [`server/explanations.js`](server/explanations.js) and [`server/explanations.test.js`](server/explanations.test.js).
  - Flutter HTTP explanation client, per-account consent gating, withdrawal handling, and UI attribution (replacing `fake_explanation_service.dart`) in [`lib/core/data/authenticated_api.dart`](lib/core/data/authenticated_api.dart), [`lib/features/explanations/`](lib/features/explanations/), [`lib/features/settings/data/local_preferences_repository.dart`](lib/features/settings/data/local_preferences_repository.dart), [`lib/features/settings/presentation/settings_screen.dart`](lib/features/settings/presentation/settings_screen.dart), and [`test/data/explanation_test.dart`](test/data/explanation_test.dart).
  - Repayment preview cold-start timeout retry in [`lib/features/offers/presentation/offer_form_screen.dart`](lib/features/offers/presentation/offer_form_screen.dart) and [`test/repayment_preview_test.dart`](test/repayment_preview_test.dart).
  - Hosted verification script and documentation in [`tool/verify_render.js`](tool/verify_render.js) and [`AI_FEATURE.md`](AI_FEATURE.md).
  - Iterative tightening of explanation grounding across `e597fb1` → `c329ad5` → `18207c7` (separating rounding from interest and switching to calculator-selected exact sentence pairs).
- Managed Render secret mounting (`firebase-admin.json`) and provider credentials (`LLM_ENDPOINT`, `LLM_MODEL`, `LLM_API_KEY`) outside the repository and APK. Only fictional loan terms (e.g., 1,000 ETB, 12%, 3 months) and mock `@example.test` records are used in tests and verification.

### Final submission individual declaration (pending review and signature)

| Name | I wrote or reviewed and can explain these files | I entered no passwords, keys or personal data into an AI tool (yes / no) | Signature |
|---|---|---|---|
| Yonas Ayele Tola | `server/production.js`, `server/index.js`, `server/explanations.js`, `server/production.test.js`, `server/explanations.test.js`, `tool/verify_render.js`, `lib/core/data/authenticated_api.dart`, `lib/features/explanations/`, `lib/features/offers/presentation/offer_form_screen.dart`, `lib/features/settings/`, `test/data/explanation_test.dart`, `test/repayment_preview_test.dart`, `AI_FEATURE.md`. | | |
