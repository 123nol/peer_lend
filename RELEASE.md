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
