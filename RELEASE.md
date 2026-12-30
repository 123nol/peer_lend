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

CI green on 9443671 is not final-tag CI.

### Candidate verification

- [PR #17 run 52705689814](https://github.com/123nol/peer_lend/actions/runs/52705689814) on `b101e18`: clean analyzer, 101 Flutter tests, 88.9% handwritten coverage, browser integration and backend/Firestore suites passed. Native-build result remains separately tracked in Actions.
- [Yonatan's formal PR #16 review](https://github.com/123nol/peer_lend/pull/16#pullrequestreview-6556959691) and [PR #15 hosted test comment](https://github.com/123nol/peer_lend/pull/15#issuecomment-8182799429). The final signed APK/tag and actual human user test remain pending.

### Merged-candidate verification (30 December)

[Main CI run 52826978676](https://github.com/123nol/peer_lend/actions/runs/52826978676) at `360466412cccb61cad4e5b77c9807f5e972e6533` passed all three jobs: Flutter analysis/coverage/browser integration, Node API/Firestore rules, and Android development debug APK. Flutter logs report 119 passing tests and 2,208/2,542 handwritten lines covered (86.9%). The artifact `app-development-debug` is **not** the production APK. [PR #16 formal approval](https://github.com/123nol/peer_lend/pull/16#pullrequestreview-6565242621) and [PR #17 approval](https://github.com/123nol/peer_lend/pull/17#pullrequestreview-6558960592) preceded the merges. The production APK identity, signature, install and device results must be recorded separately.

Source audit of the merged manifest confirms INTERNET, CAMERA and POST_NOTIFICATIONS, camera hardware optional, a non-exported reminder receiver, cleartext disabled by default and backup exclusions. Merged sign-out calls reminder cancellation, receipt-vault close and loan-cache close before signing out. The associated unit/widget tests pass; [PRIVACY.md](PRIVACY.md) describes these intended flows. This is not physical confirmation. The notification code schedules future 09:00 local inexact triggers, so a newly scheduled natural delivery tonight cannot be observed before the deadline on an Addis-clock device. Record scheduling/cancellation and actual delivery separately.
