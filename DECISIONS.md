# Architectural decisions

This log records decisions evidenced by the implementation and merged PRs, rather than claiming the team adopted unimplemented plans. PeerLend is a fictional classroom prototype; it does not transfer funds or provide lending advice.

| Decision | Alternatives and rationale | Consequence / evidence |
|---|---|---|
| Feature-first Flutter UI, Riverpod state and repository boundaries | Widgets calling Firebase or REST directly would couple screens to transports and make failure testing difficult. Repository adapters and overrides permit fakes and keep state changes explicit. | `lib/core/providers/lending_providers.dart`, `lib/core/data/firestore_lending_reads.dart`; adapter tests in [PR #12](https://github.com/123nol/peer_lend/pull/12). |
| Server-owned lending writes | Direct Firestore writes could bypass participant checks or race approval and confirmation. The Node service verifies ID tokens and runs command transactions; clients read only allowed records. | `server/lending/requests.js`, `server/repayments/commands.js`, `firestore.rules`; [PR #10](https://github.com/123nol/peer_lend/pull/10), [PR #11](https://github.com/123nol/peer_lend/pull/11). |
| Deterministic simple interest in integer minor units | Floating point and AI-generated amounts can disagree with the agreed schedule. The calculator defines totals and the final instalment absorbs rounding. | `server/repayment.js`, [PR #8](https://github.com/123nol/peer_lend/pull/8): 1,000 ETB at 12% annually over three months totals 1,030 ETB. |
| Read-only account-scoped offline cache | Mutable offline writes could create conflicts or stale authorization. Drift keeps dated snapshots after successful reads, while permission errors do not permit cached fallback. Sign-out clears private rows. | [PR #9](https://github.com/123nol/peer_lend/pull/9), `LOCAL_PERSISTENCE.md`. No offline loan mutations or credentials. |
| Consent-gated server-side AI explanation | Sending arbitrary personal text or a provider key from Flutter would risk disclosure. The backend forwards limited fictional terms and the computed schedule after consent, constrains wording, and provides fallback. | [PR #15](https://github.com/123nol/peer_lend/pull/15), `AI_FEATURE.md`. Live provider success was not demonstrated on Dec 29. |
| Separate deterministic CI from live-service acceptance | Production credentials and a flaky provider should not be needed for reproducible tests. CI uses fakes/emulators; signed-device acceptance separately verifies actual production endpoints. | [PR #13](https://github.com/123nol/peer_lend/pull/13), `.github/workflows/checks.yml`, `RELEASE.md`. |

Merged features and green CI are not proof of physical-device behavior.
