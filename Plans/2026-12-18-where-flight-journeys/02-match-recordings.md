# 02 — Recognize recordings of the same journey

- **Status** · ready
- **Depends on** · [01 · Review dates](01-review-dates.md)
- **Shared context** · [One flight across recording devices](README.md)

Two phones may disagree about departure time because one stopped taking readings earlier. One may still be waiting when the other confirms arrival. This phase gives the app a single journey to display when time and location evidence agree. It leaves both recordings intact. Screens adopt the result in [phase 03](03-shared-journey.md).

## Review focus

- [Compare both ends](#which-recordings-belong-together) Do the checks allow a sparse recording while rejecting two flights that share just one airport?
- [Handle ambiguity](#what-if-there-are-three-phones) Could a third recording accidentally join two distinct trips?

## Which recordings belong together?

Two trips can have the same date and route labels. Even comparing the first and last flight timestamps directly would miss a real trip if one phone went quiet at the gate. Look for independent GPS readings placing both phones together near each end, as well as overlapping travel.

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

These numbers are conservative engineering choices to test with invented journeys. They do not change [flight recognition or correction policy](../../Where/WhereCore/Sources/DataResolution/GPSCorrectionPolicy.swift).

1. Require different known recording installations. Compare the actual union of each [assessment's supported periods](../../Where/WhereCore/Sources/DataResolution/Flights/FlightAssessment.swift). Require positive overlap covering at least half of each recording's supported duration. Count a shared interval once. Never count an intervening gap, `lastObservationAt` or a period of silence as extra support.
2. Search the 30 minutes ending at the **earlier** supported start and the 30 minutes starting at the **later** supported end, including those endpoints. Search both recorders in each window, including observations outside the narrower flight. Stop at another journey on the same recorder. This lets B's preflight observations corroborate A even though B's inferred flight starts later.
3. At each end require a pair of valid, independently recorded GPS positions within two minutes of one another. Each fix must meet the existing 250 m accuracy limit. Require great-circle distance plus both uncertainty radii to be at most 2 km. Require clearly distinct departure and destination areas, with lower-bound separation over 2 km after subtracting uncertainty. If valid fixes contradict the match, keep the trips separate.
4. A simultaneous pair hundreds of kilometers apart vetoes a match even if other observations agree. Across the flight and both endpoint windows, compare usable GPS observations from opposite recorders within two minutes of each other. If distance after subtracting both uncertainties exceeds the distance possible at the existing maximum plausible speed over that time, reject the match. Conflicting representations of a sample identity cannot support a match. Ignore duplicate callbacks as extra votes. Keep ambiguous, legacy and insufficiently supported candidates separate.

Use real observations in the scan window only. If short or sparse traces miss the proposed bounds, record the missed case alongside the false matches a relaxation could admit. Recheck both before changing a limit. Matching every possible trip is outside this phase.

## What if there are three phones?

Test pairs independently. If A matches B and B matches C, A and C may still disagree. Group a connected set only when every pair qualifies and each recorder occurs once. Otherwise leave that set separate. Each assessment appears once. A change in input ordering must never decide which trip wins.

## Steps

1. **Build a pure grouping function in WhereCore.** Use the existing [scan](../../Where/WhereCore/Sources/DataResolution/DataIssueScanner.swift) inputs, `assessment.flights` and `reads.history.rawSamples` from [ReportReader](../../Where/WhereCore/Sources/Reporting/ReportReader.swift). The projection already applies device removal. Restrict to usable GPS through the scan time. Index by recorder and time, then compare only overlapping candidates. Keep units and reasons by the policy. Add synthetic tests of both direct matches and exclusions. No daily matching, extra store read, network or saved association.
2. **Publish the grouping with the scan.** Add a read-only journey collection to [DataIssueScanResult](../../Where/WhereCore/Sources/DataResolution/DataIssueScanResult.swift) before dismissal can hide a member. Use stable member assessment IDs in deterministic order for identity within the snapshot. Preserve each assessment, including its recording source, intervals and original progress. Include singletons. Limit publication to journeys relevant to this report’s reviews or completed history, carrying any matched member needed for context. The year read includes one day of padding on either side. If it cannot supply enough evidence, keep the recordings separate. Keep groups out of correction evidence and preserve the original review, history and deadline outputs until [UI adoption](03-shared-journey.md#what-if-the-evidence-changes). Expose which members supply a pending journey’s current status so the scanner can schedule their deadlines then.
3. **Choose the shared status.** If any member is complete, use the arrival with the latest confirmation time. Preserve that member's uncertain timing and provenance. With none complete, prefer a current likely flight over waiting. Break ties deterministically by member ID. Use the union of **completed members' supported periods only** for history. Preserve gaps and compute days with the report calendar. A pending member cannot extend completed history. Recompute from scratch on the next accepted scan.
4. **Check integration.** Adapt explicit scan construction in [previews](../../Where/WhereUI/Sources/Preview/FlightReviewPreviewState.swift), [PreviewSupport](../../Where/WhereUI/Sources/Preview/PreviewSupport.swift) and [UI tests](../../Where/WhereUI/Tests/YearReportModelTests.swift) with realistic member mappings. Include the calendar inspection, review model and Resolve model test fixtures. Verify that dismissal, late evidence and recorder removal do not leave stale groups. Update the [Core README](../../Where/WhereCore/README.md#detection-notifications--the-rest). Follow [resolution](../../Where/WhereCore/Sources/DataResolution/AGENTS.md), [trajectory](../../Where/WhereCore/Sources/DataResolution/Flights/AGENTS.md) and [fixture](../../Where/WhereCore/Tests/AGENTS.md) rules.

## Acceptance and verification

From the repository root, regenerate with `./ide --no-open` if adding files. Use [running-tests](../../.agents/skills/running-tests/SKILL.md). The first suite below is proposed.

| Check | Expected evidence |
| --- | --- |
| `./test --only WhereCoreTests/FlightJourneyMatchingTests --only WhereCoreTests/FlightTrajectoryAnalyzerTests` | Match the asymmetric example, a shorter trip and an overnight trip. Vary overlap, time, distance and accuracy on both sides of the limits. Reject reverse routes, separate legs, contradictory fixes, missing endpoints, legacy sources and ambiguous chains. Reordering and exact duplicates leave membership and status stable. |
| `./test --only WhereCoreTests/DataIssueScannerTests --only WhereCoreTests/SampleCorrectionCoordinatorTests --only WhereCoreTests/FlightPointCorrectionAssessmentTests` | Compare original assessment IDs, pending states, proposals, eligible point IDs, deadlines and counts with grouping ignored. No expansion of authority. Two confirmations yield one history event in the new projection. Test dismissal, late arrivals, uncertain timing, removed devices and an invalidated scan finishing late. |
| `./test WhereCoreTests WhereUITests` and `./swiftformat --lint` | Existing readers and explicit fixtures build and pass. Scan publication changes no visible surface yet. |

## Recovery

If a candidate is unsafe, leave it separate and add the counterexample alongside a positive case. If the grouped result outlives a scan, remove that extra cache and rebuild from the accepted result. Withhold UI adoption until the matcher and protection tests pass. There is no persisted group to unwind.

## Scope and decisions

- [US-02 and US-03](README.md#user-stories) · [R-02 through R-05](README.md#requirements) cover grouping, display evidence and protected edits. [X-01 through X-04](README.md#not-required-and-explicitly-avoided) apply.
- December 18, 2026 · The owner accepted a shared result on strong matches. [Q-01 through Q-03](README.md#questions-and-resolutions) separate the agreed behavior from the proposed matching limits.

## Progress and execution record

- [ ] Verify positive and negative cases with synthetic tracks.
- [ ] Publish the read-only result and check scan, correction and fixture compatibility.
- [ ] Review, document the limits and publish.

No implementation or acceptance checks yet.

## Resume point

After an execution request and verified phase 01, build the positive and conflicting examples first. Record the tested bounds, known misses, revision, counts and delivery link here.
