# PeerLend · Milestone 2

PeerLend is a Flutter classroom prototype for fictional peer lending. Firebase Auth and Firestore run in local emulators. One Node service handles repayment previews and authenticated offer, request, and repayment commands. Drift stores an account-scoped copy of loan schedules and repayment history for read-only offline access.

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

## Demo walkthrough

1. Choose **Create an account** and register two fictional accounts with different emails and passwords of at least eight characters. As the lender, open **Offers → Create offer**, enter 1,000 ETB at 12% annual interest over three months, then select **Preview repayment**. The app should show a total of 1,030 ETB. Publish the offer and edit it while it is available.
2. As the borrower, open the offer and send a request. As the lender, approve it. As the borrower, confirm the terms and open Loan Detail.
3. As either participant, record a repayment. Sign in as the other participant and confirm it. The outstanding balance changes when the repayment is confirmed.
4. Open Loan Detail online first. Make Firestore unavailable and reload the same browser profile and origin while signed in. Verify that the dated cached copy opens and has no repayment write controls. Sign out and use another account to check that the old loan cannot be reopened.

## Optional Chrome demo with cloud Firebase

The cloud demo uses `peerlend-project` for Auth and Firestore. The Node API still runs on your machine. The commands in **Run in Chrome** start the emulator version.

1. Complete the dependency and Drift asset steps in **Run in Chrome**.
2. In the Firebase console for `peerlend-project`, enable Email/Password Authentication and publish this repository’s `firestore.rules` to the default Firestore database. Open **Project settings → General → Your apps** and register a **Web** app if the project has none. Copy its Firebase web configuration into `.dart_tool/peerlend-cloud.json` as JSON with these fields:

   ```json
   {
     "projectId": "peerlend-project",
     "apiKey": "<Web app apiKey>",
     "appId": "<Web app appId>",
     "messagingSenderId": "<Web app messagingSenderId>",
     "authDomain": "<Web app authDomain>"
   }
   ```

   These values come from the **Web app SDK configuration**. The Node API’s credentials are configured separately. [Firebase Web setup](https://firebase.google.com/docs/web/setup)

3. In Google Cloud IAM for `peerlend-project`, use a service account with **Cloud Datastore User** (`roles/datastore.user`) and **Firebase Authentication Viewer** (`roles/firebaseauth.viewer`). The API needs those permissions to change Firestore records and check token revocation. Give your Google account **Service Account Token Creator** on that service account. Enable the **IAM Service Account Credentials API** for the project. Install `gcloud` in the environment where Node runs. On WSL, follow the Debian and Ubuntu installation steps inside WSL. [Google Cloud CLI installation](https://docs.cloud.google.com/sdk/docs/install-sdk)

   Start the cloud API in a separate terminal. Replace `SERVICE_ACCOUNT_EMAIL` with the service account's email. On WSL, open the sign-in URL in Windows Chrome and enter the authorization code in the WSL terminal. The login stores Application Default Credentials where the Node SDK can find them. Keep these credentials outside the repository. [Local credentials with impersonation](https://cloud.google.com/docs/authentication/set-up-adc-local-dev-environment#service-account-impersonation)

   ```sh
   gcloud auth application-default login --no-launch-browser \
     --impersonate-service-account=SERVICE_ACCOUNT_EMAIL
   unset GOOGLE_APPLICATION_CREDENTIALS FIREBASE_AUTH_EMULATOR_HOST FIRESTORE_EMULATOR_HOST
   npm --prefix server run start:cloud
   ```

4. Start Flutter in another terminal from the same machine:

   ```sh
   flutter run -d chrome --web-hostname=127.0.0.1 --web-port=8082 \
     -t lib/main_cloud.dart --dart-define-from-file=.dart_tool/peerlend-cloud.json
   ```

   If Chrome debugging cannot attach, build and serve the same entry point, then open `http://127.0.0.1:8082`:

   ```sh
   flutter build web -t lib/main_cloud.dart --dart-define-from-file=.dart_tool/peerlend-cloud.json
   python3 -m http.server --bind 127.0.0.1 --directory build/web 8082
   ```

5. Register new fictional accounts in the cloud demo. Publish an offer and confirm it appears under **Firestore Database → Data → offers** in `peerlend-project`. Sign in as a second account to request it and complete the loan workflow from the walkthrough.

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
