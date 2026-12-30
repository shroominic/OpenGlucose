## Unreleased

- Reject ambiguous, incomplete or refused cloud responses before accepting a
  summary selection. Keep single chat completions and gateway text blocks.
  The request format remains OpenAI-compatible chat completions.

- Add `CgmHealthSnapshot.liveReadingRejected` for a live sample that
  failed validation on a connected session. The default is false.

- Treat legacy vendor readings with missing confirmation status as
  provisional. Keep explicit flags and the existing storage format.

- Add an optional `CgmHistorySyncState.retryPending` flag so automatic
  refreshes can respect a driver's scheduled retry. It defaults to false.

- Add the optional `requiresManualCleanup` flag to `CgmBondTransferPlan`.
  Plan comparison includes the local cleanup requirement as well as scope.

- Add optional manufacturer evidence to sensor variants and profiles.
  `CgmFirmwareRouter` selects one exact implementation from a fresh observation
  and keeps firmware and software revision matches separate.

## 1.1.0

- Validate provider selections against local summary statistics. Reject
  arbitrary provider text to prevent invented measurements and unsafe
  instructions. Custom providers must return a JSON selection such as
  `["average","range"]`. Keep existing insight JSON and method signatures.
  Add `generateVerifiedSummary` for local values and optional range limits.
- Add optional sensor variant, expected wear duration and sample interval to
  `CgmSessionInfo`. Add exact, unambiguous profile matching for observations
  from a driver. Restored variant metadata cannot select a live profile.
- Allow a snapshot copy to explicitly clear an unverified latest reading.
- Add validated health events and samples, repository contracts and in-memory
  implementation, timeline composition, explainable glucose analytics, weekly
  recap aggregation, and privacy-minimized AI provider/insight APIs.
- Add optional typed import provenance and platform-scoped source identity for
  activity, sleep, and heart-rate samples. Repository implementations now
  replace provenance-bearing source records deterministically and retain typed
  source-deletion tombstones; manual and legacy samples remain append-only.
- Add pure-Dart, evidence-linked meal-response analytics with deterministic
  coverage, gap, duplicate, provisional, and mixed-source qualification.

## 1.0.0

- Initial version.
