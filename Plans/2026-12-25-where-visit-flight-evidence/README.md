# Keep approximate visits out of flight speeds

A traveler can see “Arrival time uncertain” even after their phone recorded a clear stop. iOS can associate the place where they stopped with an approximate time while they were still taxiing. Where reads the distance from the previous location as movement over those few seconds. That apparent burst of speed disqualifies the stop.

The traveler should see the same flight with or without the visit. Where should keep the original visit and hold it out of day totals and flight edits until fixes establish whether it occurred after travel. The first reliable ground observation can include taxiing. It establishes neither touchdown nor gate time.

## Planning checkpoint

- 2026-12-25 at `04ee60039`. The user requested a plan only after investigating a taxiing flight. [STU-410](https://linear.app/kve/issue/STU-410) owns the work.
- Drafted both phases after source tracing, independent architecture input, [replays](#research-and-evidence) and [scope decisions](#questions-and-resolutions). [Review](#plan-review) completed. Published for review in [PR #825](https://github.com/kyleve/Stuff/pull/825). Wait for an implementation request. Start with [01](01-flight-evidence.md#resume-point) and continue to [02](02-visit-presence.md#resume-point) after its prerequisite.

## User stories

- **US-01** As a traveler, I want a later visit report to leave a well-supported flight arrival intact when I reopen Where.
- **US-02** As someone reviewing my locations, I want to keep the places I visited and control which points I correct.

## Requirements

| ID | Story | Outcome | Plan |
| --- | --- | --- | --- |
| R-01 | US-01 | For a fixed set of location fixes and scan time, inserting, repeating or reordering visits leaves the flight assessment unchanged. | [01](01-flight-evidence.md) |
| R-02 | US-01 | Require independent fixes on one device. Retain genuine contradictions, pending flights without adequate ground observations and uncertain timing after long gaps. | [01](01-flight-evidence.md) |
| R-03 | US-02 | Use fixes for both sides and the target of a border speed check. Never suggest removing a visit as airborne. Respect manual assertions and revisions. | [01](01-flight-evidence.md), [02](02-visit-presence.md) |
| R-04 | US-02 | Retain raw visits. Withhold visits from flight start until fixes confirm the stop, then count from the first ground fix. Held visits add no presence, flight action or logged day. | [02](02-visit-presence.md) |
| R-05 | US-01, US-02 | Recompute from the same device’s current evidence across gaps, years, imports and removal. Keep historical views and review consistent. Refresh widgets and the reminder badge on changes, and apply the same totals at the next scheduled summary rebuild. | [02](02-visit-presence.md) |
| R-06 | US-02 | A held visit cannot prevent today’s capture or support a live welcome. Only eligible live observations can create arrivals. | [02](02-visit-presence.md) |

## Not required and explicitly avoided

- **X-01** No new capture mode, UI, precise landing estimate, cross-device matching or backup migration. [PR #739](https://github.com/kyleve/Stuff/pull/739) addresses separate journey grouping.
- **X-02** Do not rewrite observations, change GPS provenance, relax accuracy, timing or speed limits, skip genuine dense fixes or infer arrival from silence.
- **X-03** Keep personal recordings and identifiers out of the repository, issue and PR. Use the synthetic example and existing test resources.

## Discovery

[CoreLocationSource](../../Apple/Apps/Where/WhereCore/Sources/Location/CoreLocationSource.swift#L426-L458) saves the visit coordinate and prefers its arrival date, with fallbacks for missing times. [Apple describes that date as approximate](https://developer.apple.com/documentation/corelocation/clvisit/arrivaldate). The [accuracy radius](https://developer.apple.com/documentation/corelocation/clvisit/horizontalaccuracy) describes the coordinate. A small radius cannot tell us when the phone occupied that spot.

[SampleSource.isGPS](../../Apple/Apps/Where/WhereCore/Sources/Location/LocationSample.swift) correctly includes visits and fixes. [FlightTrajectoryAnalyzer](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightTrajectoryAnalyzer.swift#L76-L125) uses that same distinction to decide which timestamps can measure motion. Even a visit too close in time to form an independent observation survives in the list checked by [FlightGroundInference](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightGroundInference.swift). If the first acceptable stop begins more than 30 minutes after supported travel, Where marks the timing uncertain.

Independent architecture review traced a second failure with a pair-by-pair exception. Inserting a visit between two contradictory fixes would suppress both comparisons. [Select fixes before building the track](01-flight-evidence.md#one-rule-for-the-whole-track) so those fixes remain neighbors. No separate groundwork is needed. [RegionStopEvidence](../../Apple/Apps/Where/WhereCore/Sources/Location/RegionStopEvidence.swift#L77-L123) already handles live visits separately and can keep its own corroboration rules.

## Research and evidence

On 2026-12-25 a local Swift replay used the current inference sources at `04ee60039` with a minimal sample decoder. Removing the conflicting visit records from the input restored an earlier stop in the reported case. That isolates the trigger. The actual cause of the discrepancy on the device remains unknown.

The [synthetic comparison](01-flight-evidence.md#the-same-stop-with-three-inputs) reproduced the failure without private data. Across all five [recorded windows](../../Apple/Apps/Where/WhereCore/Tests/Fixtures/Flights), replaying the current analyzer first with all observations and then with fixes alone kept one completed flight per window with identical arrival and confirmation times. In legacy mixed sampling, the airborne count fell from 17 to 15. Both removed IDs were visits. Four windows changed their ground ID sets, so verify endpoint labels separately. This comparison did not run the app or apply corrections.

A second architecture pass traced the new hold through [LocationHistoryReader](../../Apple/Apps/Where/WhereCore/Sources/Devices/LocationHistoryReader.swift), [scanner](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/DataIssueScanner.swift), [widget shortcut](../../Apple/Apps/Where/WhereCore/Sources/Widgets/WidgetSnapshotPublisher.swift#L116) and [live arrivals](../../Apple/Apps/Where/WhereCore/Sources/Location/RegionArrivals.swift). A late fix can change earlier days. The [projection plan](02-visit-presence.md#ownership-across-dates) covers evidence outside the requested date range and the cost of reading it.

## Execution order and planning horizon

1. [01 — Flight and border evidence](01-flight-evidence.md) establishes which observations can measure motion. Verify this independently so a visit cannot determine its own eligibility.
2. [02 — Visit presence](02-visit-presence.md) uses those assessments for reversible holds and consumer refresh. Verify the full series before delivery.

Both are selected for detailed planning now. Recheck the evidence and [resume point](02-visit-presence.md#resume-point) after 01. No later outlines.

## Shared decisions

The user selected a single rule for timed movement and a separate rule for visit visibility on 2026-12-25. Preserve raw data throughout. Phase 01 alone would still count an in-flight visit, so the user-visible change needs both phases.

## Questions and resolutions

All five decisions affect readiness. Sources and integration below are dated 2026-12-25. No deferrals.

| ID | Status | Question and impact | Answer and integration |
| --- | --- | --- | --- |
| Q-01 | closed | Can visits measure motion? R-01, R-02 | User reserved speed for fixes. [Track rule](01-flight-evidence.md#one-rule-for-the-whole-track) |
| Q-02 | closed | Where must visits remain available? R-04, R-05 | Source inspection identified raw recovery, attribution and review. [Effective history](02-visit-presence.md#keeping-edits-reversible) separates them. |
| Q-03 | closed | Should border checks follow suit? R-03 | User chose both. [Border cases](01-flight-evidence.md#steps) |
| Q-04 | closed | What about manual flight edits and retention? R-04 | User clarified that visits within a flight stay raw for recovery and drop out of presence and edits automatically. [Correction policy](02-visit-presence.md#keeping-edits-reversible) |
| Q-05 | closed | When does presence resume? R-04–R-06 | User chose confirmation followed by retroactive release from the first ground fix, including taxiing. [Examples](02-visit-presence.md#which-visits-count) |

All answers were integrated and closed on 2026-12-25 after the [consistency review](#plan-review). No open questions.

## Plan review

On 2026-12-25 at `04ee60039`, an independent reader reviewed each numbered plan before the overview. Clarified the two ground times, the border example and why visits may arrive before detection. Rechecked the two timelines against the examples.

A separate technical reviewer checked both phases against the source and contracts. The first draft clipped evidence needed to validate distant flight endpoints and missed foreground confirmation of old visit support. The reviewer rechecked the endpoint and welcome paths after revision. Added the removal cutoff control and checked the model manifest. Clarified immediate widget and badge refresh versus scheduled summaries and alerts. Rechecked the revised sections, dependency order, requirement coverage, local links and suite names.

Both plans are ready. Execution requires a new request. The standalone comparisons do not verify the proposed hold, performance, simulator behavior or protocol checks. Those checks belong to implementation.

## Review and delivery

[PR #825](https://github.com/kyleve/Stuff/pull/825) proposes [revision `d395cc73bb0c05e1254ef55c318dd21036d9a59f`](https://github.com/kyleve/Stuff/tree/d395cc73bb0c05e1254ef55c318dd21036d9a59f/Plans/2026-12-25-where-visit-flight-evidence) for 01 and 02. Implementation has not started.
