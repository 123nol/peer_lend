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

# Final milestone · PeerLend (30 December 2026)

## Integrated implementation and evidence

The merged code baseline is [`3604664`](https://github.com/123nol/peer_lend/commit/360466412cccb61cad4e5b77c9807f5e972e6533). S1–S5 lending and account-scoped offline reads, S6 local inexact reminders, S7 private optional receipt capture, and S8 consent-gated explanation interface/fallback are integrated. S8 real hosted AI success is still not established: the 30 December authenticated retest got 503 with consent enabled. Reminder delivery and device acceptance for the selected release build are tracked in the release checklist. A signed production APK from `3604664` was reported built and transferred; see its recorded digest and builder-reported metadata in [RELEASE.md](RELEASE.md#signed-production-build-and-post-merge-checks-3031-december). Final tag and attachment remain unverified. See [RELEASE](RELEASE.md), [ACCESSIBILITY](ACCESSIBILITY.md), [USER_TEST](USER_TEST.md), [AI_FEATURE](AI_FEATURE.md) and [PRIVACY](PRIVACY.md).

### Physical Android smoke test on the earlier signed candidate

On 30 December, Nolawi tested `cf447ff` on a ZTE Blade V50 Design running Android 13. The walkthrough covered fictional-account sign-in, the 1,030 ETB repayment preview, lender approval and borrower confirmation, camera permission denial with a typed-note fallback, and a private receipt on a pending repayment. The Firestore capture showed a funded offer with matching terms. [Smoke-test results and screenshots](RELEASE.md#physical-android-smoke-test-30-december-2026). The signed build from the selected merged revision still needs its own device check, including the latest reminder fix.

## Final member contributions and actual recorded reviews

| Member | Authored merged PRs (final stage) | Actual review evidence on another member's PR |
|---|---|---|
| Nolawi Assefa | [#12 adapter tests](https://github.com/123nol/peer_lend/pull/12), [#13 CI/integration](https://github.com/123nol/peer_lend/pull/13), [#14 accessibility](https://github.com/123nol/peer_lend/pull/14) | [#15 review comment](https://github.com/123nol/peer_lend/pull/15#issuecomment-8180724191); [#17 approval](https://github.com/123nol/peer_lend/pull/17#pullrequestreview-6558960592) |
| Yonas Ayele | [#15 hosted API & explanation](https://github.com/123nol/peer_lend/pull/15) | [#12 approval](https://github.com/123nol/peer_lend/pull/12#pullrequestreview-6477524879); [#13 review](https://github.com/123nol/peer_lend/pull/13#pullrequestreview-6520776811) |
| Sitotaw Ashagre | [#16 production Android & receipt camera](https://github.com/123nol/peer_lend/pull/16) | No review submission on another final-stage PR was verified in #12–#17; add genuine evidence if separately performed. |
| Yonatan Getachew | [#17 repayment reminders & evidence](https://github.com/123nol/peer_lend/pull/17), [#18 verification documentation](https://github.com/123nol/peer_lend/pull/18) | [#16 approval](https://github.com/123nol/peer_lend/pull/16#pullrequestreview-6565242621); [#15 hosted verification comment](https://github.com/123nol/peer_lend/pull/15#issuecomment-8182799429) |

[PR #18](https://github.com/123nol/peer_lend/pull/18) is a documentation-only PR merged in [`9385266`](https://github.com/123nol/peer_lend/commit/9385266d49e9a4dd71129580327bcdb7a434873e). Review and authorship attribution follows recorded GitHub evidence; a planned reviewer is not counted as a review. Each member should confirm their actual AI-use description in [AI_USAGE.md](AI_USAGE.md), including generated code retained, changes and verification. No new personal signature or declaration is claimed here.

## Exact baseline checks

[Main run 52826978676](https://github.com/123nol/peer_lend/actions/runs/52826978676), Flutter analysis/coverage job 163526731176 (on `3604664`):

```text
$ flutter pub get --enforce-lockfile
Got dependencies!
$ flutter analyze --fatal-infos --no-pub
No issues found! (ran in 8.5s)
$ flutter test --no-pub --coverage --reporter expanded -x golden
00:28 +119: All tests passed!
$ bash tool/check_line_coverage.sh
2208 of 2542 handwritten lines covered (86.9%)
```

The CI command uses locked dependencies and excludes golden tests on the runner; do not misrepresent this excerpt as a separate unrestricted local `flutter test --coverage` run. All five Android configuration helper tests passed; Chrome browser integration passed the S1–S5 story flow. Node API and Firestore rules job 163526730465 passed 26 Node tests and three emulator tests; development Android debug APK job 163528342084 passed. The only CI APK artifact is [development-debug](https://github.com/123nol/peer_lend/actions/runs/52826978676/artifacts/18272199621); not the signed release. Signed build evidence and final-tag workflow must be verified against the chosen release revision.

The fresh hosted public and consent retest is recorded in [AI_FEATURE.md](AI_FEATURE.md): public HTTP 200/200/400/401; authenticated consent-off 403 and consent-on 503. Separately the previous Dec 29 [real backend smoke](https://github.com/123nol/peer_lend/pull/15#issuecomment-8182799429) verified fictional account authorization, offer, request, confirmation and an unrelated user 403. These are backend tests, not human usability or Android acceptance.

[Post-merge main CI 52839077547](https://github.com/123nol/peer_lend/actions/runs/52839077547) on `9385266d49e9a4dd71129580327bcdb7a434873e` passed all three jobs: clean analyzer (10.5 s), 119 Flutter tests, 86.9% handwritten coverage (2,208/2,542), five Android configuration helper tests, browser integration S1–S5, 26 Node tests, three Firestore emulator tests and the development debug APK build. PR #18 changed documentation only; the signed application source remains `3604664`. The CI APK is not the signed production artifact.

## Provisional rubric self-score (before final device evidence/tag)

[Course final rubric](https://github.com/betsegawlemma/mobile-application-development-course/blob/main/project/rubric.md): levels are conjunctive, level / 4 × area points. The following is a conservative **working estimate, not an awarded or verified final score**. Higher levels should not be claimed without their missing requirements; where a partial implementation falls between literal descriptions, the lower proposed level is used for planning. Re-score once the final tag and release-build evidence are available.

| Area | Max points | Proposed level | Estimated points | One evidence sentence / limitation |
|---|---:|---:|---:|---|
| Functionality | 20 | 2 | 10.00 | S1–S5 integration passes and the earlier signed build demonstrated receipt capture; the S8 hosted answer returned 503. |
| Architecture and code quality | 15 | 3 | 11.25 | Feature-first Riverpod controllers, immutable data models and adapter interfaces, clean analyzer; exhaustive widget/repository audit not yet established. |
| Data and backend | 15 | 3 | 11.25 | Drift restart/cache, REST and Firebase adapters, tested participant rules; full screen-state coverage not established. |
| Testing | 15 | 2 | 7.50 | 119 unit/widget tests, S1–S5 browser flow and 86.9% line coverage; final-tag CI and integration for all stories not yet shown. |
| Device feature | 5 | 4 (conditional) | 5.00 | Camera is behind a receipt interface with fake-provider tests; denial and capture were also observed on the installed `cf447ff` test APK. |
| AI feature | 5 | 2 | 2.50 | Consent/withdrawal, fake model, constrained wording and fallback tested; live consent-enabled request still 503, so no production AI-success claim. |
| User experience/accessibility | 10 | 2 | 5.00 | Automated target/label/contrast and 200% text fixture checks pass; physical 360/900px, TalkBack and exhaustive icon audit not yet demonstrated. |
| Documentation | 5 | 2 | 2.50 | README setup, architecture and Android screenshots are present alongside six decisions; file-level AI disclosures still need confirmation. |
| Process | 5 | 2 | 2.50 | Four members have merged final-stage work but review evidence is missing for Sitotaw in #12–#17 and final tag is not verified. |
| Release | 5 | 2 | 2.50 | Two flavours/configurations and debug artifact verified; signed production build reported but release attachment, icon/splash and installed acceptance unverified. |
| **Working total** | **100** | | **60.00** | Conditional estimate; do not count unresolved tests or adviser marks as earned. |

## Open acceptance gates

- Verify the reported signed APK's digest, certificate, application ID and source commit against the release attachment; record actual installation, icon/splash and real device outcomes. Do not use development-debug as the release artifact.
- Record the three-task consenting-user session and two observed problems with fixes and retests in USER_TEST. The README screenshots document the team's earlier Android smoke test.
- Record real accessibility and reminder scheduling/cancellation observations, with natural reminder delivery pending unless genuinely observed on the exact build.
- Resolve/retest the live AI 503; record the actual outcome along with sanitized deployment information.
- Verify the final candidate CI, immutable final tag, signed production attachment and presentation materials; preserve m1/m2. Reconcile the rubric score and individual declarations with actual evidence.

## Post-submission verification — 31 December 2026 (EAT)

**Historical submission preserved.** `final` and `main` resolved to [`18e46f0`](https://github.com/123nol/peer_lend/commit/18e46f06e0b035ec96f2422f5806c7e06bc0b642) at the start of this review. The tagged, submitted group estimate remains **60.00/100**. This is supplemental evidence from a new branch; it does not change the tag, publication date, signed release, grading or instructor acceptance. The submitted [tag CI](https://github.com/123nol/peer_lend/actions/runs/52847457702) passed all three jobs, exact commit checkout confirmed in the logs: clean analyzer (9.2s), 119 Flutter unit/widget tests, 2,208/2,542 handwritten lines (86.9%), browser S1–S5, 26 Node tests, three emulator tests, and development debug APK. The [attached production APK](https://github.com/123nol/peer_lend/releases/tag/final) was independently downloaded, SHA-256 and RSA-3072 v2 signature verified, with package and manifest identity confirmed. See [RELEASE.md](RELEASE.md#post-submission-release-attachment-verification--31-december-2026-eat). Installation of this exact APK remains unverified.

### Fresh source checks

Clean checkout of exact `final`, 31 December, Flutter 3.47.7 / Dart 3.13.5 on Linux x86-64. Online pub resolution stalled and was stopped, including a 45-second retry (exit 124). Exact missing pub archives were downloaded and their SHA-256 values checked against the lockfile; the locked offline command succeeded with no dependency drift. Analysis/test commands used the same locked packages without reentering online pub resolution. Do not describe these as successful unrestricted online commands.

```text
$ flutter pub get --offline --enforce-lockfile
Got dependencies!
4 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
exit=0

$ flutter analyze --fatal-infos --no-pub
No issues found! (ran in 13.5s)
exit=0

$ flutter test --no-pub --coverage --reporter expanded
00:25 +119: All tests passed!
exit=0

$ bash tool/check_line_coverage.sh
2208 of 2542 handwritten lines covered (86.9%)
exit=0
```

Tracked tree remained clean. [Actual command output](docs/evidence/post-submission-2026-12-31/final-source-checks.txt).

### Follow-up source and tests

The tested code tree is [`7cabca4`](https://github.com/123nol/peer_lend/commit/7cabca4f1f81322276a1720b82dc2ab77ca8a67c); exact Git tree `a45531a3675bed1d0c0951ac56623393c77ee850`, verified against the local tree after testing. Changes:
- Home distinguishes pending/failed request data from actual zero; Requests handles a confirmed loan's pending/failed/missing read with feedback and retry. Regression tests fail against the original two widgets, pass after correction.
- Settings no longer incorrectly denies local receipt photo storage, and its demo-state dropdown expands at 360px / 200% scale (original 11px overflow).
- Additional tests cover remote offer edit/explanation states, confirmed-request loan state, stale HTTP 409, malformed stored preference data, session restore error/retry, privacy disclosure, and the 13 normal app/auth routes at 360/900px and 1×/2× text scale.
- Extended S1–S5 fixture integration to S6 denied reminder permission, S7 private receipt + account cleanup, and S8 consent, permitted fictional mock reply, 503 fallback/retry and withdrawal. All eight scenarios passed in a temporary Flutter host harness; Chrome compiled and served but the sandbox could not initiate a WebDriver session. These local fixtures are not a live provider/native-device test; hosted browser integration was subsequently verified by CI as recorded below.

```text
$ flutter pub get --offline --enforce-lockfile
Got dependencies!

$ flutter analyze --fatal-infos --no-pub
No issues found! (ran in 9.9s)

$ flutter test --no-pub --coverage --reporter expanded
00:18 +135: All tests passed!

$ bash tool/check_line_coverage.sh
2237 of 2556 handwritten lines covered (87.5%)
```

[Combined source checks](docs/evidence/post-submission-2026-12-31/follow-up-source-checks.txt), [regression results](docs/evidence/post-submission-2026-12-31/regression-results.txt), and [screen-by-screen state audit](DATA_STATE_AUDIT.md). The final-tag workflow remains historical evidence. [PR #20 CI run 52857077056](https://github.com/123nol/peer_lend/actions/runs/52857077056) on `4397415e82a27d778bbc83fb5cd1e69a892ce3e0` passed all three jobs: analyzer clean (7.3 s), 135 Flutter unit/widget tests, 2,237/2,556 handwritten lines (87.5%), real Chrome fixture integration S1–S8, Node/Firestore emulator tests, and development debug APK build. CI is not a production provider or installed-device test. Source inspection found no tracked Google services JSON, keystore, Admin secret, `.env` or private-key markers in the current tree using filename/content-pattern checks. This is not a claim of exhaustive historical secret scanning. Firebase/REST interfaces, account-scoped Drift restart tests, and the tagged rules tests support the data criterion.

### Proposed supplemental rubric estimate (team confirmation required)

Levels are conjunctive; this is a conservative draft for review using the evidence above, not an awarded mark or a rewrite of the submitted 60.00. Scores still dependent on team confirmation or manual evidence remain provisional. The candidate's code differs from the signed APK; the instructor decides whether to accept supplemental work.

| Area | Points | Draft level | Draft points | Evidence and remaining limitation |
|---|---:|---:|---:|---|
| Functionality | 20 | 2 | 10.00 | Lending flows and earlier camera walkthrough established; S8 actual hosted provider response still 503, S6 physical delivery unverified. |
| Architecture and code quality | 15 | 3 (carry-forward, provisional) | 11.25 | Feature-first interfaces/Riverpod and clean analyze; exhaustive widget business-logic audit is not established. |
| Data and backend | 15 | 4 (proposed) | 15.00 | Screen audit and dependent-state fixes, Drift file reopen, REST/Firebase interfaces, limited key scan and final-tag rules tests support the level. Physical-device offline restart remains separate. |
| Testing | 15 | 2 (carry-forward planning value; reassessment pending) | 7.50 | 135/135, 87.5%, green final-tag CI, eight fixture stories now pass in hosted Chrome CI. This is not evidence of the literal Level 2 conditions; see the testing rubric inventory below for higher-level evidence and remaining uncertainties. |
| Device feature | 5 | 4 (carry-forward, conditional) | 5.00 | Receipt camera interface/fake tests for denial/permanent denial/unavailable/cancelled/failed and captured case; prior physical denial/capture only on `cf447ff`; rebuilt APK device acceptance remains pending. |
| AI feature | 5 | 2 | 2.50 | Consent, disclosure, constrained wording and slow/refused/wrong-output tests; consenting live provider remains unverified, fallbacks not counted as AI success. |
| User experience/accessibility | 10 | 3 (proposed) | 7.50 | Consistent theme, 13 route/layout checks at 360/900px and contrast/labels in sampled viewports, responsive Settings fix; no exhaustive device/TalkBack acceptance. |
| Documentation | 5 | 2 | 2.50 | README/screenshots/architecture, decisions, disclosure addendum; members must confirm their own changes and declarations, real user-test observations outstanding. |
| Process | 5 | 2 | 2.50 | `m1`, `m2`, `final` exist and all four authored merged PRs; no review by Sitotaw found on another member's #12–#19, earlier milestone review gaps remain. |
| Release | 5 | 3 (proposed) | 3.75 | Distinct development/production application IDs and configured endpoints; downloaded signed production attachment verified, privacy paths documented; default launcher/splash and exact physical installation remain to be accepted. |
| **Working total** | **100** | | **67.50** | Draft uplift of 7.50 from post-submission source, test and binary evidence, not a change to the final-tag score. |

**Testing reassessment.** The browser CI is no longer a blocker. The [pinned rubric](https://github.com/betsegawlemma/mobile-application-development-course/blob/0411da7d6351911160067986c304b4c96529521f/project/rubric.md) requires a fake and failure test for every repository, four widget states for each data-loading screen, a test per main story, at least 60% filtered line coverage and green final-tag CI. The [testing inventory](DATA_STATE_AUDIT.md#testing-rubric-inventory-after-pr-ci) records verified evidence and outstanding test-depth questions. Level 2 was carried forward before the additional CI completed; its literal description does not fit the observed breadth or green tagged CI. Keep the historical 67.50 draft identifiable rather than imply a verified award. If the remaining scope is resolved and the instructor accepts the supplemental evidence, Testing Level 3 (11.25/15) gives 71.25/100 and Level 4 (15/15) gives 75.00/100, holding all other rows fixed. Neither is a claim that the unchanged submitted tag contains the follow-up changes.

**What still needs team evidence:** current consenting hosted AI HTTP 200 with `source: ai` or diagnosed 503; exact rebuilt APK device check with two participants, confirmed balance and receipt cleanup; offline restart, reminder delivery, TalkBack/200% physical checks; actual consenting three-task user session plus two real issues/fixes/retests; member-specific disclosure and authentic review records; presentation material. See [USER_TEST.md](USER_TEST.md) (human observations pending), [AI_FEATURE.md](AI_FEATURE.md) (last hosted retest), [AI_USAGE.md](AI_USAGE.md) (pending member confirmation) and [ACCESSIBILITY.md](ACCESSIBILITY.md). No live accounts, service configuration, release keystore or final tag changed in this follow-up.
