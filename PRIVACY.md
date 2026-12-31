# PeerLend privacy and data safety

PeerLend is a classroom project for fictional accounts, offers, loans, and repayments. Contact the project team through the repository for questions. Use fictional details when registering or recording a repayment.

Firebase Auth in the local emulator receives the display name, email, and password for registration or sign-in. The local Node service verifies the session token for changes to lending records. The Firestore emulator stores offer terms, requests, loan schedules, and repayments. Signed-in users can see available offers and their own offers. Private requests, loans, and repayment notes are visible to the participants in the relevant loan or request. The classroom service operator can access the emulator data.

Preview sends the entered terms to the REST service to calculate a schedule. The service saves an offer when the user publishes it. Optional AI explanations use the configured Node service after the signed-in account gives consent. A deterministic fallback is available. The hosted Dec 29 provider call returned HTTP 503. See [AI_FEATURE.md](AI_FEATURE.md). A shared repayment note is visible to both loan participants. An optional private receipt note and Android camera photo stay on the device.

Signing out cancels scheduled reminders and clears the local loan cache and private receipt storage for that account. The app has no account or remote record deletion control. Ask the project team to clear classroom emulator data. Privacy changes are recorded in this file alongside updates to the app.

| Data | Collected | Purpose | Third-party sharing | Optional | Encrypted in transit | Deletion | Code |
|---|---|---|---|---|---|---|---|
| Name, email, password | Local Auth emulator | Register and restore accounts | Classroom emulator only | Required for an account | Local HTTP | Emulator operator | `firebase_auth_repository.dart` |
| Firebase ID token | Local REST service | Identify the actor on writes | Classroom service only | Required for writes | Local HTTP | Sign-out ends the client session | `authenticated_api.dart`, `server/repayments/auth.js` |
| Offer terms and owner display name | Firestore emulator | Browse and edit offers | Available offers visible to signed-in demo users | Optional until publishing | Local emulator HTTP | Emulator operator | `server/offers/commands.js`, `firestore.rules` |
| Requests, schedules, repayment dates and amounts, optional notes | Firestore emulator | Share agreements and confirm repayments | Related participants and emulator operator | Optional until using the flow. Notes are optional. | Local emulator HTTP | Emulator operator | `server/lending/requests.js`, `server/repayments/commands.js`, `firestore.rules` |
| Unpublished preview terms | Local REST service | Calculate the expected total and instalments | Classroom service only | Optional | Local HTTP | Preview does not persist terms | `server/index.js`, `server/repayment.js` |

Reminder and AI consent preferences, and a read-only copy of loan balances and schedules, stay on the device. The local loan cache omits notes, photos, passwords, and tokens. Firebase manages the local session separately.

## Optional AI processing and current verification

The authenticated explanation endpoint sends limited fictional principal, annual rate, term and deterministic calculator output to the configured provider only after consent. Names, account IDs, ID tokens, passwords, repayment notes, photos, and free text are not sent to the provider. PeerLend does not persist prompts or replies in its application records. Provider retention has not been verified; use fictional data only. The old simulated-explanation preference is not provider consent. Withdrawal prevents future requests and hides the reply, but cannot recall an already-transmitted request.

| Data | Destination | Optional? | Protection / deletion |
|---|---|---|---|
| Consent preference | Account-scoped `shared_preferences` | Yes | Can be switched off in Settings. |
| Numeric fictional terms and schedule | Node explanation service; configured provider after consent/authentication | Yes | Production HTTPS, provider credentials kept server-side; external retention unverified. |
| Loan snapshots | Account-scoped Drift on-device | Used for offline reading | Dated, read-only, cleared on sign-out; notes and credentials excluded. |

### Android repayment reminders

The Android notification service stores local scheduling dates, opaque alarm identifiers, and a one-way account fingerprint so an offline session restoration cannot adopt another account’s alarms. No raw account ID is stored in the reminder service. The notification contains generic text without names, loan amounts or identifiers. It does not send reminder data to a remote service. Android notification permission is requested when reminders are enabled; if refused or unavailable, due dates remain visible in-app. Turning off reminders or signing out cancels scheduled notices; confirmed payments and changed schedules trigger reconciliation. Inexact alarms may deliver later than 09:00. Physical-device verification remains pending.

| Android permission | Purpose | Data access |
|---|---|---|
| `android.permission.INTERNET` in the main manifest | Connect to Firebase and the REST API | Network access. |
| `android.permission.CAMERA` | Optional receipt capture, requested only on capture | Camera only. No gallery or broad storage permission is requested. |
| `android.permission.POST_NOTIFICATIONS` (Android 13+) | Optional local repayment reminder display | No personal financial data in generic notification; permission can be refused. |

## Production Android data flows

The production flavour is configured for Firebase Auth and Cloud Firestore in
`peerlend-project` and the Render HTTPS service. This describes the configured
paths, not a completed device test. The development data flows above remain
emulator-only. Use fictional accounts and records on either flavour. Production
uses HTTPS and forbids cleartext HTTP. See [AI_FEATURE.md](AI_FEATURE.md) for
the separately consented explanation service and provider failure handling.

| Data | Production destination | Purpose / access | Optional | Deletion |
|---|---|---|---|---|
| Display name, email, password | Firebase Auth over TLS | Account creation and authentication; Firebase manages credentials | Required for an account | Team administrator; no in-app account deletion |
| Firebase ID token | Render REST API over HTTPS | Authenticated commands, participant checks | Required for writes | Sign-out clears client session; service follows Firebase token validity |
| Offers, requests, schedules, repayment notes and amounts | Cloud Firestore via authenticated API and reads | Lending records; visibility governed by Firestore rules and server participant authorization | Notes optional; records required for the chosen flow | Team administrator; no in-app remote record deletion |
| Unsaved repayment preview terms | Render REST API over HTTPS | Deterministic calculation; not saved as an offer until publishing | Optional | No offer persisted by preview |
| Explanation input (calculated terms, not contact details) | Render explanation service and configured AI provider only after consent | Optional explanation; no change to deterministic arithmetic | Optional; consent can be withdrawn | Review provider retention with the team before distributing |

The local account-scoped cache and preferences remain isolated by Android app
ID across development and production. No Firebase Admin key, AI provider key or
release keystore belongs in the app or repository.


## Private receipts

| Data | Location | Purpose and visibility | Optional | Network transfer | Deletion |
|---|---|---|---|---|---|
| Receipt photo and private typed note | Android app-private support directory, scoped by owner account, loan and repayment ID | Personal evidence for the recorder; never shown to the other participant | Yes | None by the app; not included in Firestore, REST, or AI payloads | Discard unsaved form; remove draft photo; delete saved receipt from Loan Detail; clear this account on sign-out |
| Camera temporary file | App cache | Capture result only; copied into memory, then removed | Yes | None by the app | Removed after reading; lost capture results discarded at startup; any residual cache is OS-managed |

Android backup is disabled and explicit Android 12+ cloud/device-transfer
rules exclude app files, databases and preferences. No broad media permissions
are requested. Non-Android builds have a session-only private receipt note;
camera capture is Android-only. The system camera UI and device behavior must
be checked on the signed Android build. Use fictional receipts rather than
identifying photographs.

## Post-submission UI disclosure reconciliation — 31 December 2026 (EAT)

The tagged Settings screen incorrectly said "no photo is stored" for Firebase-backed accounts, despite the Android private receipt implementation described above. The follow-up corrects the in-app text to disclose local private receipt notes/photos, no transfer to Firestore or AI requests, and account-scoped sign-out cleanup. A [regression widget test](test/widgets/privacy_settings_test.dart) fails against the original text and passes with the corrected copy. This is a source/UI wording correction, not a change to storage or network behavior, and is not present in the originally attached APK. Provider retention and a team-managed support email remain unverified checklist items; no new guarantee or address is asserted.
