# Firebase Auth and repayment commands

This change keeps `lib/main.dart` on the existing demo data sources. The separate Auth entry point connects to a local Firebase emulator, not a deployed project. The lending integration PR will connect the real session, live loan and repayment reads, and local cache cleanup together.

## Run Auth locally

Use Flutter 3.47.7 and the Firebase CLI. Start the emulator from the repository root:

```sh
firebase emulators:start --only auth --project demo-peer-lend
```

In another terminal:

```sh
flutter pub get
flutter run -d chrome -t lib/main_auth_emulator.dart --web-port=8082
```

Use a fictional email and password. Register, refresh the page to verify session restoration, and sign out to verify that protected routes no longer open. The default Auth emulator address is `127.0.0.1:9099` on Chrome; `FIREBASE_AUTH_HOST` and `FIREBASE_AUTH_PORT` Dart defines override it.

## Run the repayment server

From the repository root, stop the Auth-only emulator and start both emulators with the test configuration:

```sh
firebase emulators:start --config server/repayments/firebase.test.json \
  --only auth,firestore --project demo-peer-lend
```

This test configuration denies direct Firestore client access. The integration PR supplies rules and account-scoped reads. In another terminal:

```sh
npm ci --prefix server/repayments
FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 \
FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 \
GCLOUD_PROJECT=demo-peer-lend npm start --prefix server/repayments
```

The standalone service listens on `127.0.0.1:8083`. The signed-in client sends a Firebase ID token and never supplies the acting user's ID. The server looks up that identity in the loan, checks the instalment and allocated amount in a transaction, and confirms only when the other participant asks. Repeating the same record command returns the existing repayment instead of allocating the amount a second time.

The two routes are:

- `POST /loans/{loanId}/repayments` with `instalmentId`, `amountMinor`, `recordedAt`, `operationId`, and optional `note`.
- `POST /loans/{loanId}/repayments/{repaymentId}/confirm` with an empty JSON object.

Both return a JSON `repaymentId` on success. The integration can serve the handlers alongside the preview service, set the repayment API base URI, use account-scoped Firestore repayment reads, and connect the sign-out hook to clear the local account cache. The client does not update confirmed balances optimistically or fall back to demo writes when the authenticated API fails.

## Checks

```sh
flutter analyze --fatal-infos
flutter test --coverage
npm test --prefix server/repayments
```

The server suite runs isolated checks by default. Set both emulator host variables and `GCLOUD_PROJECT=demo-peer-lend` as above to run the real-emulator fixture too. This PR does not provision a Firebase project or use real borrower data.
