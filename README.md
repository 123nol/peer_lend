# PeerLend · Milestone 2

PeerLend is a Flutter classroom prototype for fictional peer lending. Firebase Auth and Firestore run in local emulators. One Node service handles repayment previews and authenticated offer, request, and repayment commands. Drift stores an account-scoped copy of loan schedules and repayment history for read-only offline access.

## Run in Chrome

Install Flutter 3.47.7, Node.js 24.12 or newer, a current Firebase CLI, Java 25 for the Firestore emulator, and Chrome. Run these commands from the repository root.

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

Use the same browser origin and profile when testing a restart so the app can find its saved session and cache. If Flutter cannot attach to Chrome, run `flutter run -d web-server --web-hostname=127.0.0.1 --web-port=8082` and open `http://127.0.0.1:8082` in Chrome.

For a host or port override, pass `FIREBASE_AUTH_HOST`, `FIREBASE_AUTH_PORT`, `FIRESTORE_HOST`, `FIRESTORE_PORT`, or `PEERLEND_API_URL` with `--dart-define`. Use the same emulator project across Flutter and the server. The API permits the default Flutter origins on port 8082. Set `PEERLEND_APP_ORIGINS` to a comma-separated list if you serve Flutter from a different origin.

## Demo walkthrough

1. Register two fictional accounts. As the lender, create an offer for 1,000 ETB at 12% annual interest over three months. Preview a total of 1,030 ETB, publish the offer, and edit it while it is available.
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
