# PeerLend privacy and data safety

PeerLend is a classroom project for fictional accounts, offers, loans, and repayments. Contact the project team through the repository for questions. Use fictional details when registering or recording a repayment.

Firebase Auth in the local emulator receives the display name, email, and password for registration or sign-in. The local Node service verifies the session token for changes to lending records. The Firestore emulator stores offer terms, requests, loan schedules, and repayments. Signed-in users can see available offers and their own offers. Private requests, loans, and repayment notes are visible to the participants in the relevant loan or request. The classroom service operator can access the emulator data.

Preview sends the entered terms to the local REST service to calculate a schedule. The service does not store an offer until the user publishes it. Optional AI explanations use the configured Node service only after the signed-in account gives consent; deterministic fallback remains available. The hosted Dec 29 provider call returned HTTP 503. See AI_FEATURE.md. The Milestone 2 repayment form stores optional notes with the repayment. It captures no receipt photos.

Signing out clears the local loan cache for that account. The app has no account or remote record deletion control. Ask the project team to clear classroom emulator data. Privacy changes are recorded in this file alongside updates to the app.

| Data | Collected | Purpose | Third-party sharing | Optional | Encrypted in transit | Deletion | Code |
|---|---|---|---|---|---|---|---|
| Name, email, password | Local Auth emulator | Register and restore accounts | Classroom emulator only | Required for an account | Local HTTP | Emulator operator | `firebase_auth_repository.dart` |
| Firebase ID token | Local REST service | Identify the actor on writes | Classroom service only | Required for writes | Local HTTP | Sign-out ends the client session | `authenticated_api.dart`, `server/repayments/auth.js` |
| Offer terms and owner display name | Firestore emulator | Browse and edit offers | Available offers visible to signed-in demo users | Optional until publishing | Local emulator HTTP | Emulator operator | `server/offers/commands.js`, `firestore.rules` |
| Requests, schedules, repayment dates and amounts, optional notes | Firestore emulator | Share agreements and confirm repayments | Related participants and emulator operator | Optional until using the flow. Notes are optional. | Local emulator HTTP | Emulator operator | `server/lending/requests.js`, `server/repayments/commands.js`, `firestore.rules` |
| Unpublished preview terms | Local REST service | Calculate the expected total and instalments | Classroom service only | Optional | Local HTTP | Preview does not persist terms | `server/index.js`, `server/repayment.js` |

Reminder and example-explanation preferences, and a read-only copy of loan balances and schedules, stay on the device. The local loan cache omits notes, photos, passwords, and tokens. Firebase manages the local session separately.

## Optional AI processing and current verification

The authenticated explanation endpoint sends limited fictional principal, annual rate, term and deterministic calculator output to the configured provider only after consent. Names, account IDs, ID tokens, passwords, repayment notes, photos, and free text are not sent to the provider. PeerLend does not persist prompts or replies in its application records. Provider retention has not been verified; use fictional data only. The old simulated-explanation preference is not provider consent. Withdrawal prevents future requests and hides the reply, but cannot recall an already-transmitted request.

| Data | Destination | Optional? | Protection / deletion |
|---|---|---|---|
| Consent preference | Account-scoped `shared_preferences` | Yes | Can be switched off in Settings. |
| Numeric fictional terms and schedule | Node explanation service; configured provider after consent/authentication | Yes | Production HTTPS, provider credentials kept server-side; external retention unverified. |
| Loan snapshots | Account-scoped Drift on-device | Used for offline reading | Dated, read-only, cleared on sign-out; notes and credentials excluded. |

### Android repayment reminders

The Android notification service stores local scheduling dates, opaque alarm identifiers, and a one-way account fingerprint so an offline session restoration cannot adopt another account’s alarms. No raw account ID is stored in the reminder service. The notification contains generic text without names, loan amounts or identifiers. It does not send reminder data to a remote service. Android notification permission is requested when reminders are enabled; if refused or unavailable, due dates remain visible in-app. Turning off reminders or signing out cancels scheduled notices; confirmed payments and changed schedules trigger reconciliation. Inexact alarms may deliver later than 09:00. Physical-device verification remains pending.

Current merged baseline contains a demo receipt control only; actual camera capture and permission behavior require separate verification. No device acceptance or production release is established by automated tests.

| Android permission | Purpose | Data access |
|---|---|---|
| `android.permission.INTERNET` in debug and profile manifests | Connect to the development API and emulators | Network access. No device data permission is granted. |
| `android.permission.POST_NOTIFICATIONS` (Android 13+) | Optional local repayment reminder display | No personal financial data in generic notification; permission can be refused. |
