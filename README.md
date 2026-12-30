# PeerLend · Final release candidate

PeerLend is a Flutter classroom prototype for fictional peer lending. Development Firebase Auth and Firestore run in local emulators. One Node service handles repayment previews and authenticated offer, request, and repayment commands. Drift stores an account-scoped copy of loan schedules and repayment history for read-only offline access.

## Run in Chrome

Install Flutter 3.47.7, Node.js 24.12 or newer, Firebase CLI 16.0.1, Java 25 for the Firestore emulator, and Chrome. Run the commands from the repository root in the same environment. On WSL, use the Flutter, Java, Node, and Chrome installations inside WSL. Check that `java -version` reports Java 25 before starting the emulators.

```sh
flutter pub get
npm --prefix server ci
curl -fL https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-3.5.2/sqlite3.wasm -o web/sqlite3.wasm
dart compile js -O4 --no-source-maps web/drift_worker.dart -o .dart_tool/drift_worker.dart.js
cp .dart_tool/drift_worker.dart.js web/
```

Compile the worker again when the locked Drift or SQLite version changes. Use the SQLite WASM release matching `sqlite3` in `pubspec.lock`. [Drift web setup](https://drift.simonbinder.eu/platforms/web/)

Start each process in a separate terminal.

```sh
firebase emulators:start --only auth,firestore --project demo-peer-lend
```

```sh
FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 npm --prefix server start
```

```sh
flutter run -d chrome --web-hostname=127.0.0.1 --web-port=8082
```

Use the same browser origin and profile when testing a restart so the app can find its saved session and cache.

### Serve a compiled build if Flutter cannot attach to Chrome

With Python 3 available, run the following from the repository root, then open `http://127.0.0.1:8082` in Chrome.

```sh
flutter build web
python3 -m http.server --bind 127.0.0.1 --directory build/web 8082
```

For a host or port override, pass `FIREBASE_AUTH_HOST`, `FIREBASE_AUTH_PORT`, `FIRESTORE_HOST`, `FIRESTORE_PORT`, or `PEERLEND_API_URL` with `--dart-define`. Use the same emulator project across Flutter and the server. The API permits the default Flutter origins on port 8082. Set `PEERLEND_APP_ORIGINS` to a comma-separated list if you serve Flutter from a different origin.

### If Firestore exits with `Address already in use`

Check `firestore-debug.log`. If the combined emulator command exits with a bind error, run Auth and Firestore separately. This example uses Firebase CLI 16.0.1 and Firestore emulator 1.23.0. Leave each process running in its own terminal. Use free loopback ports if any of the example ports are already occupied.

```sh
firebase emulators:start --only auth --project demo-peer-lend
```

```sh
export FIREBASE_EMULATORS_PATH="$PWD/.dart_tool/firebase-emulators"
firestore_jar="$FIREBASE_EMULATORS_PATH/cloud-firestore-emulator-v1.23.0.jar"
if [ ! -f "$firestore_jar" ]; then
  firebase setup:emulators:firestore
fi
java -jar "$firestore_jar" --project_id demo-peer-lend --host 127.0.0.1 \
  --port 28782 --webchannel_port 28783 --websocket_port 28784 --rules firestore.rules
```

Use the same Firestore port in the Node and Flutter commands.

```sh
FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 FIRESTORE_EMULATOR_HOST=127.0.0.1:28782 npm --prefix server start
```

```sh
flutter build web --dart-define=FIRESTORE_PORT=28782
python3 -m http.server --bind 127.0.0.1 --directory build/web 8082
```

Open `http://127.0.0.1:8082` in Chrome. If you run the emulator tests below, use `FIRESTORE_EMULATOR_HOST=127.0.0.1:28782` there too.

## Android development and production

Development uses the existing app ID `com.example.peer_lend` and local Firebase
emulators. Start Auth, Firestore and the Node server as above, then run:

```sh
flutter run --flavor development
flutter build apk --flavor development --debug
```

The `production` flavour uses the shared `peerlend-project` Firebase Auth and
Cloud Firestore and the team's `https://peerlend-api.onrender.com` API. It never
selects emulators, and Android rejects cleartext HTTP in this flavour.

1. Confirm the production application ID with the Firebase project owner. The
   proposed ID is `com.peerlend.app`; if a different production ID is already
   registered, set `ORG_GRADLE_PROJECT_peerLendProductionApplicationId` to that
   ID when building. Register or select the exact Android client in
   `peerlend-project`, then download its `google-services.json`. Enable email
   and password Auth and verify the team's published Firestore rules. Do not
   use web app Firebase options or the server's Admin service account.
2. Set up the group's intended release keystore using Flutter's [Android
   signing guide](https://docs.flutter.dev/deployment/android#sign-the-app).
   Keep the keystore and `android/key.properties` local and backed up securely.
   `key.properties` must specify `storeFile` (absolute path or relative to
   `android/`), `storePassword`, `keyAlias` and `keyPassword`. Never commit them.
3. With Flutter 3.47.7, Python 3 and the Android SDK installed, build from the
   repository root. The helper reads only the matching Android client options,
   generates a temporary Dart configuration and invokes the signed release
   build. Keep the downloaded JSON outside the repository.

```sh
flutter pub get --enforce-lockfile
bash tool/build_production_android.sh /absolute/path/to/google-services.json
```

The expected artifact is `build/app/outputs/flutter-apk/app-production-release.apk`.
Production builds are rejected without the signing configuration and client
options. The app fails closed if its Firebase project or API configuration is
invalid. CI intentionally builds only the development debug APK; do not upload
that as the production release.

Before distribution, verify the package on the Android SDK toolchain:

```sh
APK=build/app/outputs/flutter-apk/app-production-release.apk
apkanalyzer apk summary "$APK"
apkanalyzer manifest permissions "$APK"
apkanalyzer manifest debuggable "$APK"
apksigner verify --print-certs "$APK"
```

Check the chosen production application ID, INTERNET permission, non-debuggable
status and the intended release certificate fingerprint. Install the exact
signed APK on a physical device away from the development host, with fictional
accounts and the group's approval for cloud fixture writes. Check the complete
lending flow, including confirmation by the other participant, and the offline
read-only and consent/refusal paths. Record the tested SHA and APK hash. A
successful API or emulator test is not a substitute for this phone test.

## Demo walkthrough

1. Choose **Create an account** and register two fictional accounts with different emails and passwords of at least eight characters. As the lender, open **Offers → Create offer**, enter 1,000 ETB at 12% annual interest over three months, then select **Preview repayment**. The app should show a total of 1,030 ETB. Publish the offer and edit it while it is available.
2. As the borrower, open the offer and send a request. As the lender, approve it. As the borrower, confirm the terms and open Loan Detail.
3. As either participant, record a repayment. Sign in as the other participant and confirm it. The outstanding balance changes when the repayment is confirmed.
4. Open Loan Detail online first. Make Firestore unavailable and reload the same browser profile and origin while signed in. Verify that the dated cached copy opens and has no repayment write controls. Sign out and use another account to check that the old loan cannot be reopened.

## Verification commands

```sh
flutter analyze --fatal-infos
flutter test --coverage
npm --prefix server test
```

Run the emulator suite against an isolated demo instance. The suite loads the repository rules and leaves fictional fixture records in the demo project.

```sh
FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 npm --prefix server run test:emulators
```


### Private receipt camera (Android)

Record a repayment, tap **Capture receipt**, and grant camera access or decline.
A private typed note is always available. The optional private receipt is
associated with the returned repayment ID only after the repayment succeeds;
the separate shared repayment note remains visible to both participants.
Reopen Loan Detail to view or delete the private attachment as the recorder.
Leaving an unsaved form discards the draft. Signing out clears private receipts
for that account. Camera is not available in the web development build, where
the private typed note is session-only. Never use identifying receipt photos.
See [PRIVACY.md](PRIVACY.md) and the physical-device checklist below.

- On the production Android APK, capture a fictional receipt, save and reopen
  the loan. Restart the app while still signed in and check the same attachment.
- Delete a receipt; repeat with cancellation, denial and permanent denial.
- Sign out; sign in to another fictional account; verify no prior receipt,
  then sign back into the original account and verify cleanup.
- Record the actual device, APK revision, permission outcomes and sign-out
  evidence in the release notes. Widget tests use a fake camera, not real hardware.

## Features and scope

PeerLend is an educational app for tracking fictional peer-to-peer loan agreements, not a real-money service. It supports two participants, agreed terms, repayment records and deterministic simple-interest previews.

| Story | Capability | Evidence / status |
|---|---|---|
| S1 | Firebase account sign-in/sign-out and participant access checks | Browser/adapter tests and hosted API checks use fictional accounts. |
| S2–S4 | Publish offer, preview terms, request, lender approval, borrower confirmation | `integration_test/lending_journey_test.dart`, hosted workflow verified Dec 29. |
| S5 | Record and confirm repayments; dated cached balances and repayment history offline | `LOCAL_PERSISTENCE.md`, [PR #9](https://github.com/123nol/peer_lend/pull/9). Writes require network access. |
| S6 | In-app due dates and optional per-account reminders | Android-only local reminder implementation in this candidate: one generic, inexact 09:00 local alarm per future unpaid due day. Permission denial/unavailability leaves due dates in-app; reopen after reboot to reconcile. Tests added; device delivery and acceptance are pending. |
| S7 | Optional private Android camera receipt | Denial fallback, capture and receipt visibility were exercised on signed test build `cf447ff`. Device acceptance for the release build is pending. |
| S8 | Optional educational AI explanation with consent and deterministic fallback | [PR #15](https://github.com/123nol/peer_lend/pull/15), `AI_FEATURE.md`. Hosted provider success remains unverified. |

## Architecture

```mermaid
flowchart TD
    UI[Flutter screens / go_router] --> State[Riverpod controllers and providers]
    State --> Auth[Authentication repository]
    State --> Read[Lending read repository]
    State --> Cmd[Authenticated HTTP commands and preview]
    State --> Explain[Explanation service / consent]
    State --> Local[Drift snapshots and shared_preferences]
    Auth --> FA[Firebase Auth]
    Read --> Rules[Firestore participant read rules]
    Rules --> FS[Firestore]
    Cmd --> API[Node REST API]
    Explain --> API
    API --> Math[Deterministic repayment calculator]
    API --> Admin[Firebase Admin token verification and transactions]
    Admin --> FA
    Admin --> FS
    API -->|Allowed fictional numeric terms and calculated schedule after consent| Provider[Configured AI provider]
    API -->|Provider failure or invalid wording| Fallback[Deterministic explanation]
    Read -->|Account-scoped snapshot on transport outage| Local
```

Development uses local Auth/Firestore emulators and a local REST service. The hosted service uses HTTPS and checks Firebase credentials. [PR #16](https://github.com/123nol/peer_lend/pull/16) adds the production Android configuration. The earlier signed test build ran on a physical Android phone. Device acceptance for the release build remains pending. No server credential or AI provider key belongs in Flutter.

## Android screenshots

These screens are from the signed Android smoke-test build `cf447ff` on Android 13. The offer and receipt use fictional data.

| Offer terms and repayment preview | Camera permission denied | Saved private receipt |
|---|---|---|
| <img src="docs/evidence/android-cf447ff/offer-details.jpg" width="220" alt="Offer Detail showing a 1,030 ETB total and three instalments"> | <img src="docs/evidence/android-cf447ff/camera-denied.jpg" width="220" alt="Repayment form showing camera permission denied and a private typed-note fallback"> | <img src="docs/evidence/android-cf447ff/saved-private-receipt.jpg" width="220" alt="Loan Detail showing a fictional receipt attached to a pending repayment"> |

| Borrower request | Android permission prompt | Receipt capture draft | Counterparty repayment |
|---|---|---|---|
| <img src="docs/evidence/android-cf447ff/borrower-request.jpg" width="180" alt="Borrower request pending"> | <img src="docs/evidence/android-cf447ff/camera-permission-prompt.jpg" width="180" alt="Android camera permission dialog"> | <img src="docs/evidence/android-cf447ff/receipt-draft.jpg" width="180" alt="Fictional receipt photo and note before saving"> | <img src="docs/evidence/android-cf447ff/counterparty-repayment.jpg" width="180" alt="Counterparty sees pending repayment and confirmation control, without private receipt"> |

## Evidence and user testing

- [Merged persistence PR](https://github.com/123nol/peer_lend/pull/9), [adapter tests](https://github.com/123nol/peer_lend/pull/12), [integration CI](https://github.com/123nol/peer_lend/pull/13).
- [Dec 29 hosted account verification](https://github.com/123nol/peer_lend/pull/15#issuecomment-8182799429). The backend accepted authenticated fictional offer/request/approval/confirmation, denied an unrelated account and rejected missing AI consent. The consent-enabled hosted AI request returned HTTP 503; no live AI output was verified. HTTPS API success is not Android evidence.
- [Post-merge main CI 52839077547](https://github.com/123nol/peer_lend/actions/runs/52839077547) on `9385266d49e9a4dd71129580327bcdb7a434873e` passed all three jobs: clean analyzer (10.5 s), 119 Flutter tests, 86.9% handwritten coverage (2,208/2,542), five Android configuration helper tests, browser integration S1–S5, 26 Node tests, three Firestore emulator tests and the development debug APK build. PR #18 changed documentation only; the signed application source remains `3604664`. The CI APK is not the signed production artifact.
- [CI for merged commit 9443671](https://github.com/123nol/peer_lend/actions/runs/52505276257) passed and produced a debug APK, not the signed release. [PR #16 CI](https://github.com/123nol/peer_lend/actions/runs/52701728504) passed separately; signed-device acceptance remains pending.
- [Decisions](DECISIONS.md), [user test](USER_TEST.md), [accessibility](ACCESSIBILITY.md), [privacy](PRIVACY.md), [AI disclosure](AI_USAGE.md), [release checklist](RELEASE.md). See the [Android smoke-test results](RELEASE.md#physical-android-smoke-test-30-december-2026). The structured user-test session remains pending.
