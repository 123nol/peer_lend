# PeerLend loan explanations

Open a fictional offer, choose **Explain these terms**, and review the consent switch. The amount, interest, total and schedule remain visible with AI off. Enabling the switch permits a request now and when opening explanations for this account. Turn it off here or in Settings to stop future requests. Withdrawal hides the reply and prevents sending during token refresh. It cannot recall a request already sent.

The device keeps this preference per account. Permission for the old local simulation does not enable external processing. The reminders preference is preserved.

## Data and calculations

Flutter sends `POST /explanations` to the same API as lending commands, with a Firebase ID token in the Authorization header. The server verifies the session, requires boolean consent and rejects additional fields. For example, a fictional 1,000 ETB loan at 12% annually for three months uses this body.

```json
{"consent":true,"principalMinor":100000,"annualRateBps":1200,"months":3}
```

The Node calculator returns 103000 minor units in instalments of 34333, 34333 and 34334. The provider receives just those calculated fields and the three numeric inputs alongside an educational prompt derived from the same terms. No account, offer ID, token, password, name, free text, note or client-supplied schedule is included. Only the server uses the provider credential. PeerLend does not persist prompts or replies. Check the selected provider's retention policy before use.

The calculator determines which interest and payment statements apply. The model selects a pair of plain English sentences from those possibilities. The server checks the entire pair and returns the approved wording. A reversed claim about interest, an incorrect statement about rounding or any added advice triggers the local explanation. The choices distinguish a zero rate from interest rounded to zero, and a single payment from even or uneven instalments. The response contains `source` set to `ai` and an `explanation` string. Flutter labels AI-selected wording and displays figures separately from its deterministic calculator. This feature is for classroom learning only.

Missing configuration, refusal, unrecognized wording, network failure or a provider timeout after seven seconds produces a local explanation and a retry option. Flutter also handles client timeouts. Offline demo mode skips the request. This fallback requires an offer whose terms are already available.

## Render web service

Use the team repository and the reviewed feature commit. Use the Node runtime, root directory `server`, build command `npm ci --omit=dev`, start command `npm run start:production` and health path `/health`. Disable automatic deployments until the team approves a release. Confirm the Live commit in Render Events before recording results for a new build.

1. Mount the existing **peerlend-project** service account as a [Render secret file](https://render.com/docs/configure-environment-variables#secret-files) named `firebase-admin.json`. Keep the file outside the repository and APK.
2. Set `GOOGLE_APPLICATION_CREDENTIALS=/etc/secrets/firebase-admin.json`, `GCLOUD_PROJECT=peerlend-project`, `NODE_ENV=production` and `NODE_VERSION=24.24.0`. Leave `PORT` to Render. Remove emulator variables and `PEERLEND_APP_ORIGINS`. Requests with an Origin header are denied for the Android-only deployment.
3. Set `LLM_ENDPOINT` to the approved full HTTPS OpenAI-compatible chat completions URL, `LLM_MODEL` to the provider's model ID, and `LLM_API_KEY` in Render's secret environment. The model must support `messages`, `max_tokens` and a text completion with finish reason `stop`. Leave all three unset to run with local fallback only. Partial configuration fails startup.
4. The service acquires an Admin access token and probes Auth and Firestore with random identifiers before listening on `0.0.0.0:$PORT`. These probes require user lookup and document read access. The lending handlers also require the existing server write permissions. No rules, indexes or records are changed by startup. Health reports readiness at startup, not ongoing provider availability.

## Hosted verification

The team service is [https://peerlend-api.onrender.com](https://peerlend-api.onrender.com/health). Use the base URL without the health path for Android. From the repository root, run the public checks with Node 22 or later.

```bash
API=https://peerlend-api.onrender.com
node tool/verify_render.js
```

Yonas reported Render commit `c329ad5` live on December 29, 2026. His HTTPS checks returned 200 for health in 1.71 seconds, 200 for the preview with total 103000 and instalments [34333, 34333, 34334], 400 for zero months and 401 for an unauthenticated offer. Those checks do not establish authenticated behavior or the status of a later build.

### Optional live account checks

Only run this with team permission to create fictional records **and** send the sample terms to the configured provider. Each run creates up to three Firebase Auth accounts under `@example.test`, one offer, one request, one loan and normal command tracking records in **peerlend-project**. The records remain, even if a later check fails. The script never deletes anything. It uses random passwords in memory, checks the published offer through the [Firestore REST API](https://firebase.google.com/docs/firestore/reference/rest/v1/projects.databases.documents/get) and attempts a repayment with a nonexistent instalment and an unrelated account.

Use the **project number** and **Web API key** for peerlend-project from the team Firebase configuration. The [Firebase Auth client API](https://firebase.google.com/docs/reference/rest/auth) must allow email and password signup. Use a private Bash terminal. Keep all keys and sign-in details out of chat. Do not use the Admin file or the LLM credential here.

```bash
set +x
read -r -p 'peerlend-project number > ' project_number
read -rs -p 'Firebase Web API key > ' web_key
printf '\n'
printf '%s' "$web_key" | FIREBASE_PROJECT_NUMBER="$project_number" node tool/verify_render.js --create-fixtures --consent
unset web_key project_number
```

Look for 403 with consent off, a successful Firestore read, 403 for the unrelated account, and 200 with AI-selected wording. A 503 is a fallback, not proof of a working provider. For a separate device check, let the service idle, then tap **Preview repayment** in the production app. If the eight-second timeout expires, tap **Retry preview** once the service has started. The automated preview test simulates this timeout. It does not measure a live cold start.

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

The production Android flavour uses the shared bootstrap in `lib/main.dart`,
registered `peerlend-project` Android client options and the Render HTTPS base
URL. See the [Android setup and signing steps](README.md#android-development-and-production).
The development flavour and its CI debug build remain emulator-backed. Yonatan
can verify participant denial, opt-in, withdrawal and offline behavior on the
team device. Nolawi can match the deployed Render commit, signed APK build and
exact final-tag checks before coordinating release. The Android wiring does not
establish that the hosted AI provider or physical-device flow works.

### Hosted retest — 30 December 2026, 23:35–23:37 EAT

Public verifier rerun against the live Render URL from the merged source `3604664`: health HTTP 200 (7,462 ms), repayment preview HTTP 200 (111 ms) with total 1,030 ETB and instalments 343.33 / 343.33 / 343.34 ETB, invalid zero-month terms HTTP 400 (100 ms), unauthenticated offer write HTTP 401 (99 ms). The readiness response does not identify the deployed revision; neither this nor the previous reported `c329ad5` establishes which commit is live now.

A narrow authenticated retest used the verified `peerlend-project` client, one fresh fictional account and the same sample inputs only. No new loan or offer was created. Consent off returned **403 `consent_required`** (2,018 ms); consent on returned **503 `explanation_unavailable`** (5,294 ms), no `source: ai` and no explanation text. The account remains in Firebase. The live model path is not accepted. The prior authenticated lending/participant-denial evidence is [PR #15](https://github.com/123nol/peer_lend/pull/15#issuecomment-8182799429); the deterministic fallback is tested locally, not a live-model success.

Render's dashboard required sign-in and the deployed revision, model, endpoint and provider diagnostics were not accessible to this retest. The service deliberately returns the same public error when configuration is absent, the provider rejects/errors/times out, or the constrained wording/finish-reason check fails. Do not infer which cause applies from 503 alone. The service owner should confirm the current live commit and all three LLM settings (without disclosing values), then inspect sanitized status/finish reason and verify the model returns one allowed sentence from each list, in order, with finish reason `stop`. Do not weaken arithmetic validation or mislabel the local fallback as AI. No service setting or deployment was changed in this retest.
