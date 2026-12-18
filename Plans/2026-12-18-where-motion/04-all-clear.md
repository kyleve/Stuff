# 04 — Press the seal when Resolve reaches All clear

- Status: executing
- Depends on: None
- Shared context: [Overview](README.md) · [STU-387](https://linear.app/kve/issue/STU-387/stamp-all-clear-after-the-last-issue-is-resolved) · Audit idea 4

## Two paths to the same screen

Open Resolve with nothing to fix. The checkmark seal and All clear are already there, still and quiet. Now dismiss the last issue in a busy report. When the correction succeeds and a fresh scan agrees, let that same seal press into place and draw its check once, with a restrained impact on contact. Keep the title, description and Done available throughout.

[ResolveModel](../../Where/WhereUI/Sources/Resolution/ResolveModel.swift) can remove a row after a write, before the report’s next scan. A flight can also leave a review behind even when its proposed correction is dismissed. Playing the stamp whenever the empty view appears would celebrate passive changes, return visits and some incomplete corrections.

## What earns a stamp

The existing [Resolve screen](../../Where/WhereUI/Sources/Resolution/ResolutionView.swift) decides when to show All clear. Add a disposable record of one user action to this sheet only. Record the current scan revision at submission. Check the first new scan result accepted by the report after submission, even if the scan started earlier. Either the action or the scan can finish first. Both must succeed. Play only on the visible All clear screen at the root of Resolve, never under a pushed editor.

| Illustrative sequence in one opening | Result |
| --- | --- |
| Dismiss succeeds → last row disappears → same scan read again | Keep the static seal. A repeated revision adds no evidence. |
| Fresh empty scan → save succeeds behind a detail → return to the empty root | Press once on return. |
| Save succeeds → fresh empty scan while root is visible | Press once in place, even if the text appeared earlier. |
| Save succeeds → scan retains a flight review → later sync clears it | Neither scan earns a stamp. |
| Save fails, scan fails, sheet closes or year changes → late success | Stay quiet, including on scan retry or reopening. |

[Store notifications](../../Where/WhereCore/Sources/WhereServices.swift) also cover background imports and carry no transaction identifier. A scan revision identifies a result. It cannot prove this edit alone emptied the list. A successful edit to a current issue can qualify even if sync also cleared another row. A backfill changed to unrelated dates cannot. A fresh submission can qualify after a failure. Retrying a scan alone cannot.

Two scans can finish between screen updates. If the first still has work and the second is empty, a view that reads only the latest value could stamp a passive change. Remember that the first result ruled out this attempt, even while an editor covers the list. Never change the write or scan protocol to produce an effect.

## Steps

1. At the sheet's [issue list](../../Where/WhereUI/Sources/Resolution/ResolutionIssueList.swift), scope an optional action context to the selected issue or review and its pushed editors. At submission, capture the opening, selected year, current target ID, unique attempt, the validity token described below and baseline successful [resolution source](../../Where/WhereUI/Sources/Resolution/ResolutionSource.swift) revision. Require a loaded, error-free source containing that target. Reject unrelated backfill ranges. A new submission invalidates the prior attempt. Other entry points receive no context.
2. Report success from the operation that knows its result. For swipe and [both days correct](../../Where/WhereUI/Sources/Resolution/AbruptChangeDetailView.swift), hook the successful write inside `ResolveModel.dismiss`, which catches failures. Include successful [backfill](../../Where/WhereUI/Sources/Manual/ManualDayView.swift), [relabel or reset](../../Where/WhereUI/Sources/Elsewhere/DayRelabelView.swift) and [flight or point corrections](../../Where/WhereUI/Sources/Resolution/FlightDayDetailView.swift) reaching `.applied` or `.pointApplied` for that attempt. Invalidate on failure, stale target or cancellation. Keep existing navigation, including point review staying open.
3. In [YearReportModel](../../Where/WhereUI/Sources/Model/YearReportModel.swift), keep a presentation-only validity token. Replace it synchronously on the main actor when accepting a distinct scan with any issues or reviews, a scan or report failure, loss of source, year change or deactivation. Keep it unchanged for duplicate reads and successful empty scans. Completed flight history alone is fine. Do this at publication, before a view can skip a result. Keep the current load task, request checks, retry and badge behavior.
4. At the sheet above the navigation root, compare the token captured on submission with the current one. Discard on mismatch, scene inactivity or closing the sheet. Ignore obsolete callbacks. Require a successful scan with a revision different from the baseline and empty issues **and** reviews. Recheck the token and source at delivery, including when returning from a detail.
5. Consume once when both facts hold, the latest scan is still empty and the root’s actual `NoResolutionIssues` branch is visible and active. Drop the event before animating so a remount cannot replay it. Animate just the seal, preserving its current resting artwork and label. In static mode show the finished mark immediately. Stop on interruption. Never push, pop, rescan or delay dismissal for motion.

## Acceptance and verification

For R-04 and R-08, drive the table deterministically through model tests, including same-year reopen and a newer attempt superseding the old one. Publish nonempty → empty and failure → empty in the same main-actor turn before a redraw, both at the root and behind a detail. Neither sequence can earn a stamp. In a mounted sheet test successful swipe and a nested save returning to the root. Preserve loading, failure, Retry, retained mixed flight reviews, accessible text and Done. Exercise all submission paths, direct entries outside Resolve, passive clearing, immediate exit and physical feedback. Expect one visible mark and at most one impact per qualifying action, zero otherwise. Check that service call counts and correction results are unchanged (X-02, X-03).

```sh
./test --only WhereUITests/ResolveModelTests \
  --only WhereUITests/ResolutionViewTests \
  --only WhereUITests/YearReportModelTests \
  --only WhereUITests/FlightReviewModelTests
./test --snapshots --only WhereUISnapshotTests/ResolutionViewSnapshotTests --review
```

## Recovery

If a late result stamps the wrong opening, disable the decorative consumer, reproduce that order with controlled results and fix invalidation. Keep the normal static empty branch and correction flow usable throughout.

## Scope and decisions

[US-04](README.md#user-stories) · [R-04 and R-08](README.md#requirements) · [X-01 through X-04](README.md#not-required-and-explicitly-avoided). Apply the [shared checks](README.md#implementation-checks) alongside the checks above.

The owner selected idea 4 on December 18, 2026. [Q-01](README.md#questions-and-resolutions) covers the planning horizon. The mechanics here are proposed [design decisions](README.md#shared-decisions).

## Progress

- [x] Cover the two completion orders and invalidation cases.
- [x] Connect Resolve-only submissions and the visible seal.
- [x] Record simulator evidence, review and publish.
- [ ] Finish the hands-on acceptance checks below.

## Execution record

December 18, 2026 · implementing on `codex/motion-04-all-clear` from [the reviewed plan](https://github.com/kyleve/Stuff/commit/9db30b3df920c3ca613d829e1fae09b90a29fd63).

- `./test --only WhereUITests/ResolutionViewTests --skip-architecture --skip-host-tests --no-generate` — Passed the recorded iPhone 17 simulator run on iOS 27.2, including all three result sequences for swipe and nested relabel.
- `./test --only WhereUITests/ResolveModelTests --only WhereUITests/ResolutionViewTests --only WhereUITests/YearReportModelTests --only WhereUITests/FlightReviewModelTests --only WhereUITests/WhereStylesheetTests --only WhereUITests/FlightReviewPresentationTests --only WhereUITests/DataResolutionSettingsViewTests --skip-architecture --skip-host-tests --no-generate --no-build` — All 91 tests across seven suites passed with the corrected destination context and explicit active-scene host.
- `./test --snapshots --only WhereUISnapshotTests/ResolutionViewSnapshotTests --review --timings --record never --skip-architecture --skip-host-tests --no-generate` — All 22 Resolve images passed with existing references.
- `./test --architecture-only` — No architecture violations.
- `./swiftformat --lint (changed Swift files) and ./sf-symbols --lint` — Passed on the phase 04 changes.

The first distinct scan and a successful write must agree in the same opening of Resolve. Tests caught the day editor losing its action on the second navigation push. Both routes now forward the action. The nested test observes a redraw behind the detail before checking that the seal waits for the empty root. A failed scan or remaining review cancels the pending confirmation even if a later scan is empty.

The simulator verified the ordering and the final state. Confirm the impact at contact, VoiceOver focus, the full press at normal speed and its reduced-motion counterpart on a phone.

Reviewed the changes against `codex/motion-03-day-inspection` and published [`702257f3e`](https://github.com/kyleve/Stuff/commit/702257f3e493d9ba54a364c0349b171bb4347d23) in [PR #750](https://github.com/kyleve/Stuff/pull/750). The linked issue remains in review.

## Resume point

Use [PR #750](https://github.com/kyleve/Stuff/pull/750) for the remaining hands-on checks above. Record the result here before marking the phase complete.

## Outcome

Opening an empty report and resolving the final issue used to look the same. Press the seal once when a successful action in Resolve and a fresh empty scan agree. A retained flight review, failed scan or interrupted session keeps the ordinary static result.
