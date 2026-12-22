# PeerLend release checklist

- [x] The Flutter package identifies the build as PeerLend version `0.1.0+1`. The current Android application ID is `com.example.peer_lend`.
- [ ] Choose the final application ID and verify the app icon and splash screen on a physical device.
- [x] The development configuration uses the `demo-peer-lend` Auth and Firestore emulators and the local REST endpoint.
- [ ] Define a production flavor and HTTPS endpoints, deploy rules to that environment, and check release logs and configuration before distributing a build.
- [x] Run Flutter analysis, widget tests, Node tests, and emulator tests. The local database tests cover reopening and explicit account-cache cleanup.
- [ ] Complete the Android TalkBack audit, contrast and 200% text-scale checks, and quality checks for every supported theme and language.
- [ ] Configure release signing and keystore backup. Build a signed Android package, verify its size, and retain debug symbols if obfuscation is enabled.
- [x] Document the emulator data flows, permissions, and deletion limits in [PRIVACY.md](PRIVACY.md).
- [ ] Decide the tester distribution channel, write installation steps, and confirm installation on a clean device.
- [ ] Decide how the group will collect feedback and review crash reports.
- [ ] Complete the group reviews, verify the merged commit on the course toolchain, and tag it.
