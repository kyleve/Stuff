# 02 — Recognize recordings of the same journey

- **Status** · complete
- **Depends on** · [01 · Review dates](01-review-dates.md)
- **Shared context** · [One flight across recording devices](README.md)

## Summary

Two phones on the same flight can disagree about departure time and whether the traveler has arrived.

1. **Group recordings when travel overlaps and both ends of the route agree.** Keep conflicting or ambiguous trips separate.
2. **Keep both recordings intact.** Each fresh scan rebuilds the match in memory so later evidence can separate the trips. Screens use the result in [phase 03](03-shared-journey.md).

## Review focus

- [Rebuild after sync](#when-does-a-match-change) Can a late reading separate two trips without either phone modifying the other’s data?
- [Compare both ends](#which-recordings-belong-together) Do the checks allow a sparse recording while rejecting two flights that share just one airport?
- [Handle ambiguity](#what-if-there-are-three-phones) Could a third recording accidentally join two distinct trips?

## Where does a match live?

Where saves GPS observations. It infers a flight separately for each phone when it scans those observations. If one phone stops reporting, it can still send more evidence later. Marking its recording as superseded could hide the very readings that disprove a match.

Keep the conclusion in the existing [scan result](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/DataIssueScanResult.swift) in memory. Give the new code a home in `Apple/Apps/Where/WhereCore/Sources/MultiDeviceReconciliation/`. Start with two flight-specific types.

- `FlightJourneyReconciler.swift` compares the available recordings in a pure function. It has no store, network, clock or cache of its own.
- `FlightJourney.swift` describes one inferred trip, its member assessments, shared status and completed travel periods. A recording without a match forms a journey of its own.

The folder leaves room for other kinds of data if a second use case emerges. Flight evidence defines the rules here. No generic protocol, service registration or cleanup job is needed.

## Which recordings belong together?

Two trips can have the same date and route labels. Even comparing the first and last flight timestamps directly would miss a real trip if one phone went quiet at the gate. Look for independent GPS readings placing both phones together near each end, as well as overlapping travel.

**Supported travel** covers periods of observed flight motion or corroborated displacement. Silence alone adds no travel time.

**Illustrative example.** The phones have nearby GPS readings at each end. Some of B's readings fall outside its supported travel. These can place the phones together without extending B's flight.

| Recorder | Near origin | Supported travel | Near destination |
| --- | --- | --- | --- |
| A | 11:56 AM | Noon to 6 PM | 6:04 PM |
| B | 11:57 AM | 2 PM to 5:50 PM | 6:05 PM |

The travel overlaps for 3 h 50 min, more than half of each span. Assume positions at each end agree within the limits below, with no competing evidence. A lacks the sequence of slow readings needed to confirm arrival. B has that sequence.

| Change only this input | Decision | Why |
| --- | --- | --- |
| Both endpoint pairs agree and B alone confirms arrival | One confirmed journey | A's status stays pending in the recording detail |
| Both recordings are pending | One pending journey | Recognizing a trip cannot prove arrival |
| Only the departure pair agrees | Keep separate | The phones could have flown to different places |
| Only the long wait overlaps B's flight | Keep separate | Waiting alone cannot establish travel |
| A and B are two successive flights on one phone | Keep separate | A connection is a different journey |

### Proposed starting limits

These numbers are conservative engineering choices to test with invented journeys. They do not change [flight recognition or correction policy](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/GPSCorrectionPolicy.swift).

1. Require different known recording installations. Compare the actual union of each [assessment's supported periods](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightAssessment.swift). Require positive overlap covering at least half of each recording's supported duration. Count a shared interval once. Never count an intervening gap, `lastObservationAt` or a period of silence as extra support.
2. Search the 30 minutes ending at the **earlier** supported start and the 30 minutes starting at the **later** supported end, including those endpoints. Search both recorders in each window, including observations outside the narrower flight. Stop at another journey on the same recorder. This lets B's preflight observations corroborate A even though B's inferred flight starts later.
3. At each end require a pair of valid, independently recorded GPS positions within two minutes of one another. Each fix must meet the existing 250 m accuracy limit. Require great-circle distance plus both uncertainty radii to be at most 2 km. Require clearly distinct departure and destination areas, with lower-bound separation over 2 km after subtracting uncertainty. If valid fixes contradict the match, keep the trips separate.
4. A simultaneous pair hundreds of kilometers apart vetoes a match even if other observations agree. Across the flight and both endpoint windows, compare usable GPS observations from opposite recorders within two minutes of each other. If distance after subtracting both uncertainties exceeds the distance possible at the existing maximum plausible speed over that time, reject the match. Conflicting representations of a sample identity cannot support a match. Ignore duplicate callbacks as extra votes. Keep ambiguous, legacy and insufficiently supported candidates separate.

Use real observations in the scan window only. If short or sparse traces miss the proposed bounds, record the missed case alongside the false matches a relaxation could admit. Recheck both before changing a limit. Matching every possible trip is outside this phase.

## What if there are three phones?

Test pairs independently. If A matches B and B matches C, A and C may still disagree. Group a connected set only when every pair qualifies and each recorder occurs once. Otherwise leave that set separate. Each assessment appears once. A change in input ordering must never decide which trip wins.

## When does a match change?

**Illustrative sequence for the same trip above.** Each phone uses the evidence already on that phone. The results below describe A’s scan. Phase 03 displays them.

| Event | What A derives | Work required |
| --- | --- | --- |
| A has only its own recording | One pending journey | First scan |
| B’s evidence arrives and confirms the same trip | One confirmed journey, A still pending in detail | Rebuild after store invalidation |
| The traveler reopens the day while the scan is valid | The same journey | Reuse the result in memory |
| A late pair of simultaneous readings places the phones far apart, with both flights still supported | Two separate journeys, A pending and B confirmed | Rebuild from the changed evidence |
| The app relaunches with that same evidence and evaluation time | The same two journeys | First scan rebuilds them without reading a saved match |

The [scanner](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/DataIssueScanner.swift) already decides when to reuse a result. Keep its existing key, day, scan interval and reassessment deadline. A forced refresh bypasses the cache. Committed GPS changes and imports invalidate it through [existing wiring](../../Apple/Apps/Where/WhereCore/Sources/WhereServices.swift). The next fresh scan applies the current rules, even for an earlier year. There is no history rewrite.

## Steps

1. **Use the scanner’s inputs.** Call the reconciler once per fresh scan attempt after `SampleCorrectionAssessment.assess`, before filtering dismissals. Pass `assessment.flights`, the removal-filtered `reads.history.rawSamples` from [ReportReader](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ReportReader.swift), and the scan’s time and calendar. Restrict to usable GPS through that time. The year read includes 24 hours on either side. Keep recordings separate if that window lacks enough context. [Correction transactions](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/SampleCorrectionCoordinator.swift) also call the assessment. Keeping the call in the scanner leaves these writes independent of matching.
2. **Build and test the groups.** Index by recorder and time, then compare only overlapping candidates. Keep units and reasons beside the matching rules. Use a deterministic ordering of members for journey identity within the result. Preserve every member’s source, intervals and original progress. Test both matches and exclusions.

   Two departures on one recorder can share an assessment ID if conflicting samples reuse a UUID. Keep both flights separate in that case. Distinguish them within the scan using the assessment ID and departure time. Carry that distinction through review and history lookups without changing any stored IDs.
3. **Choose the shared status.** Use the latest confirmed arrival, with its uncertainty and provenance. With none complete, prefer a current likely flight over waiting. Break ties deterministically by member ID. Expose contributing members so [phase 03](03-shared-journey.md#what-if-the-evidence-changes) can schedule their deadlines. Use the union of completed members’ supported periods for history. A pending member cannot extend it. Preserve gaps and compute days with the report calendar.
4. **Publish one result.** Add read-only journeys to `DataIssueScanResult`. Include journeys relevant to the report’s reviews or completed history, retaining matched members needed for context. Preserve the existing reviews, correction evidence, history and deadlines in this phase. Overlapping scans can compute independently. If the scanner rejects a result after invalidation or a tracked-region change, discard its journeys too. A cache hit reuses the entire accepted result.
5. **Check integration.** Adapt explicit scan construction in [previews](../../Apple/Apps/Where/WhereUI/Sources/Preview/FlightReviewPreviewState.swift), [PreviewSupport](../../Apple/Apps/Where/WhereUI/Sources/Preview/PreviewSupport.swift) and [UI tests](../../Apple/Apps/Where/WhereUI/Tests/YearReportModelTests.swift) with realistic member mappings. Include calendar inspection, review model and Resolve model fixtures. Document the read-only behavior in the [Core README](../../Apple/Apps/Where/WhereCore/README.md#detection-notifications--the-rest). Follow [resolution](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/AGENTS.md), [trajectory](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/AGENTS.md) and [fixture](../../Apple/Apps/Where/WhereCore/Tests/AGENTS.md) rules.

## Acceptance and verification

From the repository root, regenerate with `./ide --no-open` if adding files. Use [running-tests](../../.agents/skills/running-tests/SKILL.md). The first suite below is proposed. Extend [scanner tests](../../Apple/Apps/Where/WhereCore/Tests/DataIssueScannerTests.swift) for the sequence above. Follow the [scripted remote import](../../Apple/Apps/Where/WhereCore/Tests/WhereServicesTests.swift) example. Allow change notifications to coalesce and check the eventual result without forcing a refresh.

| Check | Expected evidence |
| --- | --- |
| `./test --only WhereCoreTests/FlightJourneyReconcilerTests --only WhereCoreTests/FlightTrajectoryAnalyzerTests` | Match the asymmetric example, a shorter trip and an overnight trip. Vary overlap, time, distance and accuracy on both sides of the limits. Reject reverse routes, separate legs, contradictory fixes, missing endpoints, legacy sources and ambiguous chains. Reordering and exact duplicates leave membership and status stable. Reverse two conflicting departures with the same ID and verify both remain separate. |
| `./test --only WhereCoreTests/DataIssueScannerTests --only WhereCoreTests/WhereServicesTests` | A valid cache hit keeps the revision. A forced scan and a new scanner over the same data and fixed clock reproduce the journeys under fresh revisions. Local fixes and simulated remote imports can join or split journeys even when totals stay equal. Invalidate during a suspended read and verify the old grouping cannot return. |
| `./test --only WhereCoreTests/SampleCorrectionCoordinatorTests --only WhereCoreTests/FlightPointCorrectionAssessmentTests` and the scanner checks above | Scanning leaves raw observations and attribution revisions untouched. Compare against a scan of the same inputs without grouping. Assessment IDs, progress, proposals, eligible point IDs, deadlines and counts must agree. Verify dismissal, removal cutoffs, arrival uncertainty and one completed journey for two confirmations. |
| `./test WhereCoreTests WhereUITests` and `./swiftformat --lint` | Existing readers and explicit fixtures build and pass. Check the diff for any new persistence, backup, sync or correction writes. Scan publication changes no visible surface yet. |

## Recovery

If a candidate is unsafe, leave it separate and add the counterexample alongside a positive case. If old groups return after a change, trace the store signal and scan revision. Discard rejected output as a unit and request a fresh scan. Withhold UI adoption until the matcher and protection tests pass. There is no persisted group to unwind.

## Scope and decisions

- [US-02 and US-03](README.md#user-stories) · [R-02 through R-06](README.md#requirements) cover grouping, display evidence and protected edits. [X-01 through X-05](README.md#not-required-and-explicitly-avoided) apply.
- December 18, 2026 · The owner accepted a shared result on strong matches. [Q-01 through Q-05](README.md#questions-and-resolutions) cover presentation, edit authority and the lifetime of a match. Numeric limits remain proposals.

## Progress and execution record

- [x] Verify positive and negative cases with synthetic tracks.
- [x] Publish journeys with the scan. Verify reuse, invalidation, reconstruction and unchanged source data and edits.
- [x] Review, document the limits and publish.

December 18, 2026 · Built on [phase 01](https://github.com/kyleve/Stuff/commit/0be705274bf282a40daaed3bcbb8826421aa8666) and integrated [the new banners](https://github.com/kyleve/Stuff/pull/735) at `58b3edafa`. [PR #739](https://github.com/kyleve/Stuff/pull/739) carries [the implementation at 912ace8e8](https://github.com/kyleve/Stuff/commit/912ace8e821ee0f89eef876e0863e44e04ee48d3). The merge keeps the endpoint regions and the protected day calculation.

- Verified the proposed limits on invented tracks. The shorter 3 h 50 min recording matched the six-hour recording at noon and overnight. Pairwise agreement, a 50% overlap on each track and GPS agreement at both ends within two minutes and 2 km are deliberately conservative. Sparse endpoints, weak accuracy and ambiguous chains can leave real flights separate.
- `./test WhereCoreTests WhereUITests` passed 1,874 tests on iOS 27.2. Scanner and service tests cover reuse, a fresh scanner, forced reads, invalidation during a read, removal and simulated imports. The scanner keeps both assessments and all correction inputs. No saved match, migration or new sync operation.
- Independent review identified ambiguous sample copies and the risk of assigning endpoint regions to the wrong departure. The scan now checks conflicting copies before discarding invalid fixes, orders tied observations consistently and keys route labels by recording and departure time. The reviewer rechecked the changes.
- After tightening conflict handling, ran `./test --no-generate --only WhereCoreTests/FlightJourneyReconcilerTests --only WhereCoreTests/FlightTrajectoryAnalyzerTests --only WhereCoreTests/DataIssueScannerTests --only WhereCoreTests/WhereServicesTests --only WhereCoreTests/GPSCorrectionReviewTests --only WhereCoreTests/SampleCorrectionCoordinatorTests --only WhereCoreTests/FlightPointCorrectionAssessmentTests`. All 187 tests passed, including the location and speed conflicts in both orders. `./swiftformat --lint`, the host and architecture checks, plan links and `git diff --check` passed. The checks cover invented data and local imports. Live sync remains untested.

## Resume point

Complete. [Phase 03](03-shared-journey.md#progress-and-execution-record) adopted the scan’s journey collection.
