# 01 — Keep pending reviews on travel dates

- **Status** · complete
- **Depends on** · None
- **Shared context** · [One flight across recording devices](README.md)

## Summary

When a phone misses arrival on Monday, ordinary GPS readings can make Resolve repeat the wait on Tuesday and Wednesday.

1. **Show the wait only on sampled days with evidence of flight travel.** Monday stays open for manual review. A flight across midnight can still appear on both days.
2. **Keep unresolved readings out of correction proposals.** Hiding a wait preserves existing safeguards and access to restore previously excluded points.

## Review focus

- [Preserve correction protection](#preserve-correction-protection) Could removing the extra row make an unresolved GPS point eligible for a correction?

## Which days should appear?

[SampleCorrectionAssessment](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/SampleCorrectionAssessment.swift) analyzes a trajectory before grouping all recordings by local day. It currently includes an unfinished flight on every sampled day between departure and the latest usable reading. The last reading can be from an ordinary walk days later.

Use the same **supported travel intervals** that already determine the travel dates of completed flights. Each interval represents observed flight motion or a corroborated displacement. Check each interval separately so a gap between them stays a gap. A flight crossing midnight still belongs to both sampled days. Keep the latest GPS timestamp available to explain what the phone recorded.

| Illustrative case | Result in Resolve |
| --- | --- |
| A pending flight has only Monday travel and later ordinary readings | Monday only, even with Tuesday samples from another device |
| Travel runs 11:55 PM Monday to 12:10 AM Tuesday | Both days when sampled |
| Completed flight with Monday travel, Wednesday ground confirmation and a previously excluded Tuesday GPS point in between | Keep Tuesday’s review so the traveler can restore the point. Tuesday has no historical flight indicator |
| A different flight completed on Wednesday | Keep its ready edits or completed status without Monday's wait |

## Preserve correction protection

The current pending list also controls which fixes can be proposed. Simply shrinking it can release a border correction or a whole-day travel suggestion. Keep the current protection over the original evidence window, including on dates where the informational row disappears. This intentionally leaves existing suppression of other suggestions unchanged.

At the existing review owner, distinguish assessments relevant to **correction safety** from those **shown for that day**. The following is proposed Swift pseudocode inside the existing day calculation. It omits completed-flight restoration checks, construction and error handling.

```swift
// protectedFlights includes later observations from unresolved recordings.
let visibleFlights = protectedFlights.filter { flight in
    !flight.isPending || flight.supportedIntervals.contains {
        $0.start < endOfDay && $0.end >= startOfDay
    }
}
```

Use the injected [Gregorian calendar](../../Apple/Apps/Where/Guidance/dates.md) and its next day boundary. Do not call `completedDays` on a pending flight, since it intentionally returns an empty set. Leave the existing set of sampled days and requested report year in place.

## Steps

1. **Reproduce the extra dates and fix membership together.** Extend [SampleCorrectionAssessmentTests](../../Apple/Apps/Where/WhereCore/Tests/SampleCorrectionAssessmentTests.swift) with synthetic observations from [the trajectory fixtures](../../Apple/Apps/Where/WhereCore/Tests/FlightTrajectoryTestSupport.swift). Compare the same trip before and after the later fix. Run the failing case locally before changing `review`. Use visible members for the public `GPSCorrectionReview.flights`, its representative, state and ID kind. Keep ready edits first, followed by a visible wait, then a completed review. Without any visible flight or proposal, emit no review.
2. **Keep existing safeguards in that same change.** Pass the original members into `SampleCorrectionProposal.Evidence` for [point checks](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/FlightPointCorrectionAssessment.swift), keep the original pending guard for boundary cleanup and preserve completed-only automatic edits. Keep the original sampled, protected dates on the internal assessment so [DataIssueScanner](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/DataIssueScanner.swift) can still suppress overlapping `markTravelDay` suggestions before dismissal. Do not derive this protection from the shortened public list.
3. **Check every return path.** [SampleCorrectionCoordinator](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/SampleCorrectionCoordinator.swift) must use the same membership on direct lookup and transactional reassessment. Preserve restoration on eligible completed days, authoritative manual entries, conflicting identities and the ability to dismiss or apply another proposal while a genuine wait remains. Keep historical flights and the existing scan invalidation and freshness deadlines. Document the distinction in the [Core README](../../Apple/Apps/Where/WhereCore/README.md#detection-notifications--the-rest).

These are parts of one verified fix. Follow the [resolution](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/AGENTS.md), [flight](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/AGENTS.md) and [test](../../Apple/Apps/Where/WhereCore/Tests/AGENTS.md) contracts.

## Acceptance and verification

Run from the repository root using [running-tests](../../.agents/skills/running-tests/SKILL.md). Record real counts and the behavior of the new failing case before and after the fix.

| Check | Expected evidence |
| --- | --- |
| `./test --only WhereCoreTests/SampleCorrectionAssessmentTests --only WhereCoreTests/DataIssueScannerTests` | One and two phones, either input order, ordinary later readings, an overnight flight, local year rollover and a gap. Only supported pending dates appear. Hidden tails add no badge or newly permitted drift or whole-day edit. |
| `./test --only WhereCoreTests/SampleCorrectionCoordinatorTests --only WhereCoreTests/FlightPointCorrectionAssessmentTests --only WhereCoreTests/GPSCorrectionReviewTests` | Direct lookup agrees on dates. Stale Apply writes nothing. Restoration-only days and a different completed flight's exact edits survive. Dismissal retains real pending members only. |
| `./swiftformat --lint` and review of the diff | No new writes, detector threshold or archive changes. New tests use invented positions. |

## Recovery

If a protected sample becomes editable or an unrelated proposal disappears, compare evidence and visible membership at the shared assessment before changing UI filters. Revert the incomplete change as a unit if necessary. The next scan derives the display again. No stored records need repair.

## Scope and decisions

- [US-01 and US-03](README.md#user-stories) · [R-01 and R-05](README.md#requirements) cover dates and correction safety. [X-01 through X-04](README.md#not-required-and-explicitly-avoided) apply. No cross-device matching in this phase.
- December 18, 2026 · The owner accepted limiting dates to supported travel. [Q-01](README.md#questions-and-resolutions) keeps edit authority independent in every phase.

## Progress and execution record

- [x] Reproduce the date leak, fix membership and check protected edits.
- [x] Verify the scan and coordinator, update documentation, review and publish.

- December 18, 2026 · Started from [the reviewed proposal](https://github.com/kyleve/Stuff/tree/58487e399ae9b3e59c2855db20ab02a2640065da/Plans/2026-12-18-where-flight-journeys) on [PR #739](https://github.com/kyleve/Stuff/pull/739). The old generated project referenced a removed file. Regenerating through `./test` restored the build.
- Ran `./test --only WhereCoreTests/SampleCorrectionAssessmentTests --only WhereCoreTests/DataIssueScannerTests --only WhereCoreTests/SampleCorrectionCoordinatorTests --only WhereCoreTests/FlightPointCorrectionAssessmentTests --only WhereCoreTests/GPSCorrectionReviewTests --only WhereCoreTests/FlightAssessmentTests`. Before the fix, three of 65 tests failed. One travel day created three reviews, including on direct lookup. Added separate checks for year rollover and a completed trip inside an unresolved observation window.

- The independent code review caught an expiring hidden assessment near New Year, a skipped-midnight boundary and a fixture that sorted away the reversed order. Preserved deadlines from protected evidence, used the next local day boundary for visibility and retained input order in the fixture. The reviewer rechecked the changes.
- The same six suites with `--no-generate` passed all 68 tests on iOS 27.2, including direct lookup, protected edits, dismissal and deadline expiry. The architecture and host checks, `./swiftformat --lint` and `git diff --check` passed. Delivered as [0be705274](https://github.com/kyleve/Stuff/commit/0be705274bf282a40daaed3bcbb8826421aa8666) on PR #739. This covers synthetic and existing fixtures, without a device or live sync.

## Resume point

Complete. [Phase 02](02-match-recordings.md#progress-and-execution-record) consumed these day and evidence rules.
