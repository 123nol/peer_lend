# Firebase authentication and repayment integration

Follow the root [README](../README.md) to start both emulators and the shared Node service. The Flutter entry point is `lib/main.dart`. The service verifies a Firebase ID token before accepting a lending command. Firestore rules allow participant-scoped reads. The service validates authorization again when it writes records under the Admin SDK.

An authenticated participant records a repayment with `POST /loans/{loanId}/repayments`. The request body supplies the instalment ID, amount in minor units, a date in `YYYY-MM-DD` format, an operation ID for retries, and an optional note. The server obtains the recorder's identity from the token. The other participant confirms using `POST /loans/{loanId}/repayments/{repaymentId}/confirm`. Allocations for the same instalment are serialized in Firestore, and pending repayments leave the confirmed balance unchanged.

The Drift store keeps a read-only, per-account copy of loan schedules and repayment amounts and statuses. It omits repayment notes and credentials. Sign-out clears the account copy and prevents an in-flight read from writing to it after logout.
