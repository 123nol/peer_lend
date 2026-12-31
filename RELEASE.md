# PeerLend release checklist

- [x] The Flutter package identifies the build as PeerLend version `0.1.0+1`. The development Android application ID is `com.example.peer_lend`.
- [ ] Confirm the proposed production ID `com.peerlend.app` (or the matching registered ID) and verify the app icon and splash screen on a physical device.
- [x] The development configuration uses the `demo-peer-lend` Auth and Firestore emulators and the local REST endpoint.
- [ ] Verify the registered Android Firebase client and team rules against the configured production flavour and HTTPS endpoint before distributing a build.
- [x] Run Flutter analysis, widget tests, Node tests, and emulator tests. The local database tests cover reopening and explicit account-cache cleanup.
- [ ] Complete the Android TalkBack audit, contrast and 200% text-scale checks, and quality checks for every supported theme and language.
- [ ] Supply the intended release keystore, build using the README command, verify certificate, package ID, INTERNET permission, non-debuggable status and size, and retain debug symbols if obfuscation is enabled.
- [x] Document the emulator data flows, permissions, and deletion limits in [PRIVACY.md](PRIVACY.md).
- [ ] Decide the tester distribution channel, write installation steps, and confirm installation on a clean device.
- [ ] Decide how the group will collect feedback and review crash reports.
- [ ] Complete the group reviews, verify the merged commit on the course toolchain, and tag it.

## Final acceptance evidence (not a completed release)

- [x] Dec 29 hosted public preview and authenticated fictional workflow: [recorded results](https://github.com/123nol/peer_lend/pull/15#issuecomment-8182799429) include HTTP 200, expected total 1,030 ETB, missing consent 403, unrelated account 403.
- [ ] Obtain a live consent-enabled hosted explanation, HTTP 200 and `source: ai`; previous response 503. Retain fallback.
- [ ] Integrate and verify registered production configuration ([PR #16](https://github.com/123nol/peer_lend/pull/16)); green development CI is not a signed production APK.
- [x] Verified deployed Firestore rules/indexes in the live `peerlend-project` console on Dec 30. The published Dec 22 rules match `firestore.rules` apart from whitespace; zero composite indexes and zero field exemptions match `firestore.indexes.json`. No redeployment required. This is configuration verification, not a signed-device test.
- [ ] Test the exact signed production APK on physical Android: fictional two-participant flow, unrelated-account denial, offline restart, reminder permission/delivery/cancellation, and camera denial fallback if implemented. Record commit, app ID, certificate fingerprint, APK digest and OS version without private keys.
- [ ] Test idle backend recovery, consent/withdrawal, TalkBack, 200% text and screen size/contrast checks on device.
- [ ] Complete `USER_TEST.md` with real tester, three tasks, two observed issues and actual fixes/retests. Capture genuine candidate screenshots, finalize `MILESTONE.md` rubric evidence and member-specific AI disclosures.
- [ ] Verify `final` tag, exact green CI, signed production artifact and presentation. Preserve `m1` and `m2`.

CI green on an earlier source or documentation revision is not final-tag CI.

### Candidate verification

- [PR #17 run 52705689814](https://github.com/123nol/peer_lend/actions/runs/52705689814) on `b101e18`: clean analyzer, 101 Flutter tests, 88.9% handwritten coverage, browser integration and backend/Firestore suites passed. Native-build result remains separately tracked in Actions.
- [Yonatan's formal PR #16 review](https://github.com/123nol/peer_lend/pull/16#pullrequestreview-6556959691) and [PR #15 hosted test comment](https://github.com/123nol/peer_lend/pull/15#issuecomment-8182799429). The final signed APK/tag and actual human user test remain pending.

### Merged-candidate verification (30 December)

[Main CI run 52826978676](https://github.com/123nol/peer_lend/actions/runs/52826978676) at `360466412cccb61cad4e5b77c9807f5e972e6533` passed all three jobs: Flutter analysis/coverage/browser integration, Node API/Firestore rules, and Android development debug APK. Flutter logs report 119 passing tests and 2,208/2,542 handwritten lines covered (86.9%). The artifact `app-development-debug` is **not** the production APK. [PR #16 formal approval](https://github.com/123nol/peer_lend/pull/16#pullrequestreview-6565242621) and [PR #17 approval](https://github.com/123nol/peer_lend/pull/17#pullrequestreview-6558960592) preceded the merges. The production APK identity, signature, install and device results must be recorded separately.

Source audit of the merged manifest confirms INTERNET, CAMERA and POST_NOTIFICATIONS, camera hardware optional, a non-exported reminder receiver, cleartext disabled by default and backup exclusions. Merged sign-out calls reminder cancellation, receipt-vault close and loan-cache close before signing out. The associated unit/widget tests pass; [PRIVACY.md](PRIVACY.md) describes these intended flows. This is not physical confirmation. The notification code schedules future 09:00 local inexact triggers, so a newly scheduled natural delivery tonight cannot be observed before the deadline on an Addis-clock device. Record scheduling/cancellation and actual delivery separately.

### Signed production build and post-merge checks (30–31 December)

[Post-merge main CI 52839077547](https://github.com/123nol/peer_lend/actions/runs/52839077547) on `9385266d49e9a4dd71129580327bcdb7a434873e` passed all three jobs: clean analyzer (10.5 s), 119 Flutter tests, 86.9% handwritten coverage (2,208/2,542), five Android configuration helper tests, browser integration S1–S5, 26 Node tests, three Firestore emulator tests and the development debug APK build. PR #18 changed documentation only; the signed application source remains `3604664`. The CI APK is not the signed production artifact.

The build owner reported a signed production APK from source commit `360466412cccb61cad4e5b77c9807f5e972e6533`, transferred to Yonatan for device testing. Recorded build metadata (builder-reported, not an independent binary inspection):

| Property | Reported value |
|---|---|
| Application ID | `com.peerlend.app` (registered Android client confirmed in Firebase console) |
| Version | 0.1.0 (1) |
| Size | 63.8 MB |
| APK SHA-256 | `2027222baa973aa00f4cf2164c58cc644251b63948d47d9be782ca36851ea64c` |
| Signing certificate SHA-256 | `c13f1f111a6e4d0e70b9e141cf087a5df6557e99eaa7f9869a8a93164cfba39c` |
| Signing and manifest | v2 signature verified by builder; non-debuggable; cleartext and backup disabled; INTERNET, CAMERA and POST_NOTIFICATIONS |

The seven screenshots below are from the earlier `cf447ff` test; they are not evidence of installation of the newer APK. Verify the actual release attachment against this digest, and record the final tag and remaining physical-device checks. Do not substitute the CI debug artifact.

### Physical Android smoke test (30 December 2026)

Nolawi Assefa tested Sitotaw's signed Android test APK for `cf447ff` on a ZTE Blade V50 Design (ZTE 8050), running Android 13. The screenshots show a 4G connection. Sitotaw reported verifying the signature. The APK SHA-256, application ID and certificate fingerprint were not supplied with this test record. The build predates the latest PR #17 reminder fix.

| Check | Result on `cf447ff` | Evidence |
|---|---|---|
| Registration and sign-in | Nolawi reported successful fictional lender and borrower registration, sign-out and sign-in, and recovery after an incorrect password. | Tester report. The signed-in screenshots include an account label or email and are retained locally. |
| Offer preview and Firestore readback | Offer Detail showed 1,000.00 ETB at 12% annually over three months, 30.00 ETB interest, and 1,030.00 ETB total. The instalments were 343.33, 343.33 and 343.34 ETB. A funded offer in live `peerlend-project` showed the expected stored values of 100000 minor units, 1200 basis points and 3 months. The images do not establish that this Firestore document belongs to the specific loan pictured in the app. | [Offer Detail](docs/evidence/android-cf447ff/offer-details.jpg). Firestore capture retained locally because it contains account and request identifiers. |
| Request, lender approval and borrower confirmation | The borrower sent a request, the lender approved it, and borrower confirmation opened an active loan with the agreed schedule. | [Borrower request](docs/evidence/android-cf447ff/borrower-request.jpg), plus the approval and active-loan captures retained locally. |
| Camera permission and typed fallback | Android asked for camera permission. After denial, the app displayed a retry message and left the private typed note available. Nolawi also reported that cancelling the camera returned to the form without attaching a photo. | [Android permission prompt](docs/evidence/android-cf447ff/camera-permission-prompt.jpg) and [denial and typed note](docs/evidence/android-cf447ff/camera-denied.jpg). Cancellation is from the tester report. |
| Capture, save and receipt visibility | The borrower attached a fictional receipt photo and saved a 343.00 ETB repayment. Loan Detail displayed the saved private attachment. The lender's view showed the same pending amount and the confirmation control. The photo and note were absent from the lender's view. Nolawi reported successful deletion of the private receipt. | [Draft photo](docs/evidence/android-cf447ff/receipt-draft.jpg), [saved receipt](docs/evidence/android-cf447ff/saved-private-receipt.jpg), and [lender's view](docs/evidence/android-cf447ff/counterparty-repayment.jpg). Deletion is from the tester report. |

Repeat this smoke test and the reminder checks with the signed APK built from the selected merged release revision. The repayment screenshots show a pending payment. A confirmed repayment and balance change need separate evidence.

## Post-submission release attachment verification — 31 December 2026 (EAT)

The immutable [`final` tag](https://github.com/123nol/peer_lend/tree/final) resolves to `18e46f06e0b035ec96f2422f5806c7e06bc0b642`. GitHub's [final release](https://github.com/123nol/peer_lend/releases/tag/final) was published at 00:52:32 EAT on 31 December; this records publication time, not an instructor decision about acceptance. The attached `PeerLend-production-3604664.apk` was independently downloaded and inspected with Android SDK build-tools 37.0.0, rather than relying solely on the builder's report. The [comparison](https://github.com/123nol/peer_lend/compare/3604664...18e46f0) shows documentation and smoke-test images only between the reported application source and the tag. This is traceable source/build evidence, not a byte-for-byte reproducible build or physical installation.

| Check | Result | Evidence |
|---|---|---|
| Published asset identity | **Pass** | 63,770,066 bytes; SHA-256 `2027222baa973aa00f4cf2164c58cc644251b63948d47d9be782ca36851ea64c` equals GitHub asset digest and prior builder report. |
| APK signature | **Pass** | `apksigner verify --verbose --print-certs` verifies v2 with one RSA-3072 signer, CN=PeerLend Release, O=PeerLend Team; SHA-256 certificate `c13f1f111a6e4d0e70b9e141cf087a5df6557e99eaa7f9869a8a93164cfba39c` matches the earlier report. |
| App identity and release manifest | **Pass** | `com.peerlend.app`, PeerLend, version 0.1.0 (1), min SDK 24, target SDK 36, arm64/armv7/x86_64; no debuggable flag, backup and cleartext disabled, INTERNET/CAMERA/POST_NOTIFICATIONS declared. |
| Launcher and splash resources | **Partial** | Binary has a launcher icon (default Flutter mark); the tagged source has the default launch theme/background, not a bespoke branded splash. Actual installed launcher/splash appearance: **Not run**. |
| Exact tagged CI | **Pass** | [Final-tag push run 52847457702](https://github.com/123nol/peer_lend/actions/runs/52847457702), all three jobs green at `18e46f0`. The Actions APK is development debug, not the attached production binary. |
| Installation, launch, repayment confirmation and receipt cleanup on rebuilt APK | **Not run** | Earlier `cf447ff` walkthrough remains separate. Await tester/device/build observations for the attached binary. |
| Offline restart, reminder scheduling/delivery/cancellation, TalkBack and Android 200% text | **Not run** | Await actual device observations. Widget/fixture checks and source inspection cannot establish native behavior. |

See [APK verification output](docs/evidence/post-submission-2026-12-31/release-attachment.txt). No new signed APK was built, installed or distributed as part of these checks. The `m1`, `m2` and `final` tag references were not modified. Any follow-up source changes require a separately identified build before claiming device acceptance.
