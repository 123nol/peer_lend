# PeerLend user test

## Session

- Tester (name only with consent to publish; otherwise voluntary pseudonym and relevant role): pending.
- Date, device/Android version, environment, commit and APK hash: pending.
- Facilitator: Yonatan Getachew (planned).
- Consent: explain that all accounts and loans are fictional, participation is voluntary, and screenshots/quotes are recorded only with permission. No real financial data, credentials or personal records in notes or screenshots.

## Three tasks (15 minutes)

Give each goal without click-by-click directions. Record success independently, success with prompting, failure, elapsed time, and exact confusion or error.

| Task | Prompt | Observable success | Observed result |
|---|---|---|---|
| 1 · Compare loan terms | Find a fictional 1,000 ETB offer at 12% annually over three months and tell me total and instalments. | Locates offer and identifies 1,030 ETB, instalments 343.33 / 343.33 / 343.34 ETB. | Pending. |
| 2 · Agree and record repayment | Request offer, have facilitator approve as lender, confirm, find schedule, record a fictional repayment, and have the other participant confirm. | Both participants confirm; balance changes only after confirmed repayment. | Pending. |
| 3 · Control reminders and privacy | Find Settings, change reminders, explain how denied notifications behave, then decline AI consent and locate non-AI explanation. | Finds controls and understands fallback; records unavailable features as failures rather than simulating success. | Pending. |

## Two actual findings and fixes

| Issue | Observed behavior and consequence | Change, commit/PR and retest |
|---|---|---|
| 1 | Pending observation. | Pending. |
| 2 | Pending observation. | Pending. |

## Closing questions

- Which step was hardest and why?
- What was unclear about terms or confirmation?
- What would improve the reminder or in-app due date?

Record actual feedback, and link implemented fixes and retest evidence. If a finding remains unfixed, report it accurately.

## Engineering walkthrough evidence (not human participant results)

A real HTTPS verification on Dec 29 used fictional accounts only: [recorded results](https://github.com/123nol/peer_lend/pull/15#issuecomment-8182799429). This was a backend walkthrough, rather than a human usability test or physical Android run.

| Task | Observed result |
|---|---|
| Compare terms | HTTP 200, total 1,030 ETB and instalments 343.33 / 343.33 / 343.34 ETB; invalid terms returned 400. |
| Agree and confirm loan | Signed-in publication, Firestore readback, request, approval and confirmation returned HTTP 200. An unrelated account received 403. |
| Control explanation consent | Without consent: 403. With consent: HTTP 503 after approximately 2.69 seconds; no live AI result observed. Provider configuration/response needs diagnosis and live retest. |

PR #17's second [CI run](https://github.com/123nol/peer_lend/actions/runs/52705274292) passed the backend checks, Flutter analysis, and 100 unit/widget tests, but one new permission-denial widget test failed before reaching Settings because its tap was not visible. The test was adjusted to use an authenticated fixture and the real Settings route before toggling the control. This is a test-harness correction, not a human usability finding. Fresh CI and actual physical Android checks are still needed.

An attempted separate local interactive app run could not complete its toolchain setup. No new interactive walkthrough, tester identity, physical-device screenshots or human observations are claimed.

### Follow-up verification (Dec 30, candidate `b101e18`)

[GitHub Actions run 52705689814](https://github.com/123nol/peer_lend/actions/runs/52705689814): Flutter fatal-info analysis passed; 101 unit/widget tests passed (88.9% handwritten line coverage); the real Chrome integration harness completed all five tested story flows. The harness uses fictional in-memory identities/records and a fake HTTP preview. It is not the production app or a human user session.

| Browser integration scenario | Result |
|---|---|
| S1: sign-in, correct an invalid credential, sign-out | Passed |
| S2: invalid amount feedback, valid offer preview, publish | Passed |
| S3: browse, view terms, send a request | Passed |
| S4: lender approval, borrower confirmation, open loan | Passed |
| S5: record and confirm repayment, balance changes only after other participant confirms | Passed |
| Reminder permission-denial Settings widget with fake native service | Passed (part of 101 unit/widget tests) |

The earlier missed-tap failure in the test harness was fixed and retested successfully. Real human observations and device acceptance remain explicitly pending. The separate local interactive run could not proceed because the dependency bootstrap was stopped for an unrelated cloud-metadata access risk. The prior 503 hosted AI problem remains open with its provider owner; the fallback is tested, not misreported as live AI.

### Merged candidate engineering evidence (30 December)

[Main CI 52826978676](https://github.com/123nol/peer_lend/actions/runs/52826978676), commit `360466412cccb61cad4e5b77c9807f5e972e6533`, passed all 119 Flutter unit/widget tests (86.9% handwritten line coverage), the browser integration suite, Node/Firestore checks and development debug APK build. The tests include receipt storage/account isolation/deletion, typed-note fallback on camera denied/unavailable/cancelled/failed, account-scoped loan cache and reminder permission-denial fallback. The reminder provider suite also covers offline same-account restoration, sign-out and account switching. See [ACCESSIBILITY.md](ACCESSIBILITY.md) for the automated audit. These automated tests are **not** the three-task human session, physical Android acceptance, actual reminder delivery or a live hosted AI success. The participant and observed task/fix fields above remain pending until a genuine consenting session is recorded.

[Post-merge main CI 52839077547](https://github.com/123nol/peer_lend/actions/runs/52839077547) on `9385266d49e9a4dd71129580327bcdb7a434873e` passed all three jobs: clean analyzer (10.5 s), 119 Flutter tests, 86.9% handwritten coverage (2,208/2,542), five Android configuration helper tests, browser integration S1–S5, 26 Node tests, three Firestore emulator tests and the development debug APK build. PR #18 changed documentation only; the signed application source remains `3604664`. The CI APK is not the signed production artifact.

### Physical Android engineering walkthrough (30 December)

Nolawi exercised the signed `cf447ff` test APK on a ZTE Blade V50 Design with Android 13. The walkthrough showed the offer's terms and schedule, the request and approval flow through to an active loan, and the camera permission fallback and private receipt for a pending repayment. See the [smoke-test record](RELEASE.md#physical-android-smoke-test-30-december-2026) for screenshots and tester-reported checks. The screenshots document a pending repayment and counterparty confirmation control, not a confirmed balance change. Camera cancellation and deletion are tester-reported. The participant session and the two usability findings above still need their own observations and retests.
