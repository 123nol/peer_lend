# PeerLend loan explanations

Open a fictional offer, choose **Explain these terms**, and review the consent switch. The amount, interest, total and schedule remain visible with AI off. Enabling the switch permits a request now and when opening explanations for this account. Turn it off here or in Settings to stop future requests. Withdrawal hides the reply and prevents sending during token refresh. It cannot recall a request already sent.

The device keeps this preference per account. Permission for the old local simulation does not enable external processing. The reminders preference is preserved.

## Data and calculations

Flutter sends `POST /explanations` to the same API as lending commands, with a Firebase ID token in the Authorization header. The server verifies the session, requires boolean consent and rejects additional fields. For example, a fictional 1,000 ETB loan at 12% annually for three months uses this body.

```json
{"consent":true,"principalMinor":100000,"annualRateBps":1200,"months":3}
```

The Node calculator returns 103000 minor units in instalments of 34333, 34333 and 34334. The provider receives just those calculated fields and the three numeric inputs alongside a fixed educational prompt. No account, offer ID, token, password, name, free text, note or client-supplied schedule is included. Only the server uses the provider credential. PeerLend does not persist prompts or replies. Check the selected provider's retention policy before use.

The model writes two short English sentences. The API accepts only completed responses with limited loan vocabulary and no figures. The response contains `source` set to `ai` and an `explanation` string. Flutter labels generated text and displays figures separately from its deterministic calculator. Generated wording can be wrong. This feature is for classroom learning only.

Missing configuration, refusal, unrecognized wording, network failure or a provider timeout after seven seconds produces a local explanation and a retry option. Flutter also handles client timeouts. Offline demo mode skips the request. This fallback requires an offer whose terms are already available.

## Render web service

Use the team repository and the reviewed feature commit. Use the Node runtime, root directory `server`, build command `npm ci --omit=dev`, start command `npm run start:production` and health path `/health`. Disable automatic deployments until the team approves a release. Record the successful deploy's commit and HTTPS URL in Render.

1. Mount the existing **peerlend-project** service account as a [Render secret file](https://render.com/docs/configure-environment-variables#secret-files) named `firebase-admin.json`. Keep the file outside the repository and APK.
2. Set `GOOGLE_APPLICATION_CREDENTIALS=/etc/secrets/firebase-admin.json`, `GCLOUD_PROJECT=peerlend-project`, `NODE_ENV=production` and `NODE_VERSION=24.24.0`. Leave `PORT` to Render. Remove emulator variables and `PEERLEND_APP_ORIGINS`. Requests with an Origin header are denied for the Android-only deployment.
3. Set `LLM_ENDPOINT` to the approved full HTTPS OpenAI-compatible chat completions URL, `LLM_MODEL` to the provider's model ID, and `LLM_API_KEY` in Render's secret environment. The model must support `messages`, `max_tokens` and a text completion with finish reason `stop`. Leave all three unset to run with local fallback only. Partial configuration fails startup.
4. The service acquires an Admin access token and probes Auth and Firestore with random identifiers before listening on `0.0.0.0:$PORT`. These probes require user lookup and document read access. The lending handlers also require the existing server write permissions. No rules, indexes or records are changed by startup. Health reports readiness at startup, not ongoing provider availability.

## Verify with fictional records

Run this in Bash. Use the actual Render service URL without a trailing slash. The first four responses should be 200, 200 with total 103000, 400 and 401.

```bash
read -r -p 'Render HTTPS URL > ' API
curl -i "$API/health"
curl -i --json '{"principalMinor":100000,"annualRateBps":1200,"months":3}' "$API/repayment-preview"
curl -i --json '{"principalMinor":100000,"annualRateBps":1200,"months":0}' "$API/repayment-preview"
curl -i --json '{}' "$API/offers"
```

With permission to send the sample terms, use an unrelated fictional account's current ID token and an existing fictional loan belonging to two other users. Keep shell tracing off. The first request should return 403 with `participant_required`. It references a nonexistent instalment to avoid recording a payment even with a participant token. The second should return 200 and AI prose. A 503 indicates fallback, not a successful model demonstration.

```bash
set +x
read -r -p 'Fictional loan ID > ' LOAN
read -rs -p 'Unrelated fictional account ID token > ' TOKEN
printf 'Authorization: Bearer %s\n' "$TOKEN" | curl -i -H @- \
  --json '{"instalmentId":"missing_probe","operationId":"denial_probe","amountMinor":1,"recordedAt":"2025-01-01"}' \
  "$API/loans/$LOAN/repayments"
printf 'Authorization: Bearer %s\n' "$TOKEN" | curl -i -H @- \
  --json '{"consent":true,"principalMinor":100000,"annualRateBps":1200,"months":3}' \
  "$API/explanations"
unset TOKEN
```

## Local verification and Android handoff

Use Flutter 3.47.7, Node 24, the Firebase CLI and Java as in CI. The isolated suite starts its own emulators. Run it before starting any interactive emulators.

```bash
flutter pub get --enforce-lockfile
flutter analyze --fatal-infos
flutter test --coverage
npm --prefix server ci
npm --prefix server test
bash tool/run_backend_integration.sh
```

For a local session run `firebase emulators:start --only auth,firestore --project demo-peer-lend` and start the loopback API in another terminal.

```bash
GCLOUD_PROJECT=demo-peer-lend FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 \
  FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 npm --prefix server start
```

Sitotaw's production Android entry point must use **peerlend-project** Auth and Firestore and provide the authenticated API and base URI overrides from `lib/main.dart`. Pass `--dart-define=PEERLEND_API_URL="$API"` when building that entry point. The default entry point on this branch connects to emulators even when the API URL is supplied. Its CI debug APK is for testing only. Yonatan can verify participant denial, opt-in, withdrawal and offline behavior on the team device. Nolawi can match the Render commit, APK build and green checks before coordinating release.
