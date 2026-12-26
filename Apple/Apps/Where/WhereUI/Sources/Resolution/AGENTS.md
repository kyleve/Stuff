# Flight-review contracts

Read the [module contract](../../AGENTS.md) and the [repository contract](../../../../../../AGENTS.md) first.

- Keep the raw GPS path visible in correction reviews after samples lose attribution.
  Bound display geometry without changing the evidence or edits. Never join separate recording devices into one route.
- Route automatic GPS fixes through Core's sample-correction coordinator. Keep
  stale Apply results open for review and preserve manual editing while arrival is pending.
  Show each journey's progress and keep its recordings' individual evidence visible.
  Retain pending information through Core's `dismissingProposal()` when dismissing completed-flight edits.
- Resolve historical device labels through `DeviceRecordingController.displayNames()`, not the active device list.
- Render point decisions from Core's reviewed corrections. Keep the review open after inclusion or restoration.
  Clear a pending confirmation when its evidence changes. Guard: `FlightReviewModelTests`.
- Keep each actionable flight point row as one accessible button, including its evidence and coordinate label.
  Use the recorded coordinate for its map preview, including excluded points. Keep the preview noninteractive.
- A live notice requires local participation and a visible review. Use the same scan's
  journey for status and expiry, even when another recorder confirms arrival.
  Keep edit authority per recording and label sources before actions in shared reviews.
  Guards: `YearReportModelTests` and `FlightReviewModelTests`.
