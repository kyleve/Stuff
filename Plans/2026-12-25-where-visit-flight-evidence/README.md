# Use location fixes to recognize flights and exclude overflown regions

A traveler can see “Arrival time uncertain” even after their phone recorded a clear stop. iOS can associate the place where they stopped with an approximate time while they were still taxiing. Where reads the distance from the previous location as movement over those few seconds. That apparent burst of speed disqualifies the stop.

The traveler should see the same flight with or without the visit. Where should keep the original visit and hold it out of day totals and flight edits until fixes establish whether it occurred after travel. The first reliable ground observation can include taxiing. It establishes neither touchdown nor gate time.

A fix recorded over a region can also add that region to the day until the traveler approves a correction. Where should exclude airborne points automatically, even before arrival is known. Keep the flight path available so the traveler can count a mistaken point as ground.

## Planning checkpoint

- 2026-12-25 at `04ee60039`. The user requested a plan only after investigating a taxiing flight. [STU-410](https://linear.app/kve/issue/STU-410) owns the work.
- Revision of `b8063c579` on [PR #825](https://github.com/kyleve/Stuff/pull/825). The user requested automatic exclusion of confidently airborne fixes on 2026-12-25. Integrated and reviewed the [new answers](#questions-and-resolutions) in 02a and 03. All four plans are ready. Implementation awaits a separate request. Start at the [01 resume point](01-flight-evidence.md#resume-point).

## User stories

- **US-01** As a traveler, I want a later visit report to leave a well-supported flight arrival intact when I reopen Where.
- **US-02** As someone reviewing my locations, I want to keep the places I visited and control which points I correct.
- **US-03** As a traveler, I want to fly over a place without adding it to my totals or approving a cleanup after landing.

## Requirements

| ID | Story | Outcome | Plan |
| --- | --- | --- | --- |
| R-01 | US-01 | For a fixed set of location fixes and scan time, inserting, repeating or reordering visits leaves the flight assessment unchanged. | [01](01-flight-evidence.md) |
| R-02 | US-01 | Require independent fixes on one device. Retain genuine contradictions, pending flights without adequate ground observations and uncertain timing after long gaps. | [01](01-flight-evidence.md) |
| R-03 | US-02 | Use fixes for both sides and the target of a border speed check. Never suggest removing a visit as airborne. Respect manual assertions and revisions. | [01](01-flight-evidence.md), [02](02-visit-presence.md) |
| R-04 | US-02 | Retain raw visits. Withhold visits from flight start until fixes confirm the stop, then count from the first ground fix. Held visits add no presence, flight action or logged day. | [02](02-visit-presence.md) |
| R-05 | US-01, US-02 | Recompute from the same device’s current evidence across gaps, years, imports and removal. Keep historical views and review consistent. Refresh widgets and the reminder badge on changes, and apply the same totals at the next scheduled summary rebuild. | [02](02-visit-presence.md), [03](03-airborne-presence.md) |
| R-06 | US-02 | A held visit cannot prevent today’s capture or support a live welcome. Only eligible live observations can create arrivals. | [02](02-visit-presence.md), [03](03-airborne-presence.md) |
| R-07 | US-03 | Exclude only identified airborne fixes from region presence immediately, including pending flights. Keep the path and transit day. Recompute automatically without saving edits. | [03](03-airborne-presence.md) |
| R-08 | US-02, US-03 | Count an airborne fix only by deliberate per-point ground choice. Follow GPS, including Elsewhere, across scans. Point reversal and day reset return to automatic detection. | [02a](02a-ground-decisions.md), [03](03-airborne-presence.md) |
| R-09 | US-02, US-03 | Keep flight review and recovery available without a flight issue or bulk correction. Preserve separate border suggestions and stale-edit protection. | [03](03-airborne-presence.md) |
| R-10 | US-02 | Preserve decisions across relaunch, sync and backup. Protect old history, resets and older installations. | [02a](02a-ground-decisions.md) |

## Not required and explicitly avoided

- **X-01** No new capture mode, screen, precise landing estimate, cross-device matching or in-app backup migration. Limit UI and format changes to the point decisions, flight review and compatibility work in 02a and 03. [PR #739](https://github.com/kyleve/Stuff/pull/739) addresses separate journey grouping.
- **X-02** Do not rewrite observations, change GPS provenance, relax accuracy, timing or speed limits, skip genuine dense fixes or infer arrival from silence.
- **X-03** Keep personal recordings and identifiers out of the repository, issue and PR. Use the synthetic example and existing test resources.

## Discovery

[CoreLocationSource](../../Apple/Apps/Where/WhereCore/Sources/Location/CoreLocationSource.swift#L426-L458) saves the visit coordinate and prefers its arrival date, with fallbacks for missing times. [Apple describes that date as approximate](https://developer.apple.com/documentation/corelocation/clvisit/arrivaldate). The [accuracy radius](https://developer.apple.com/documentation/corelocation/clvisit/horizontalaccuracy) describes the coordinate. A small radius cannot tell us when the phone occupied that spot.

[SampleSource.isGPS](../../Apple/Apps/Where/WhereCore/Sources/Location/LocationSample.swift) correctly includes visits and fixes. [FlightTrajectoryAnalyzer](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightTrajectoryAnalyzer.swift#L76-L125) uses that same distinction to decide which timestamps can measure motion. Even a visit too close in time to form an independent observation survives in the list checked by [FlightGroundInference](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightGroundInference.swift). If the first acceptable stop begins more than 30 minutes after supported travel, Where marks the timing uncertain.

Independent architecture review traced a second failure with a pair-by-pair exception. Inserting a visit between two contradictory fixes would suppress both comparisons. [Select fixes before building the track](01-flight-evidence.md#one-rule-for-the-whole-track) so those fixes remain neighbors. No separate groundwork is needed. [RegionStopEvidence](../../Apple/Apps/Where/WhereCore/Sources/Location/RegionStopEvidence.swift#L77-L123) already handles live visits separately and can keep its own corroboration rules.

An independent review of the overflight revision traced the existing bulk correction through [assessment](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/SampleCorrectionAssessment.swift) and [dismissal](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/GPSCorrectionReview.swift). Combining border and flight edits can hide recovery when a border proposal is dismissed. [Separate reviews](03-airborne-presence.md#keep-flight-review-available) preserve that access. The existing revision format also conflates returning to GPS with a possible ground override. [Extend the decision](02a-ground-decisions.md#what-survives-an-upgrade) before activating the new default.

## Research and evidence

On 2026-12-25 a local Swift replay used the current inference sources at `04ee60039` with a minimal sample decoder. Removing the conflicting visit records from the input restored an earlier stop in the reported case. That isolates the trigger. The actual cause of the discrepancy on the device remains unknown.

The [synthetic comparison](01-flight-evidence.md#the-same-stop-with-three-inputs) reproduced the failure without private data. Across all five [recorded windows](../../Apple/Apps/Where/WhereCore/Tests/Fixtures/Flights), replaying the current analyzer first with all observations and then with fixes alone kept one completed flight per window with identical arrival and confirmation times. In legacy mixed sampling, the airborne count fell from 17 to 15. Both removed IDs were visits. Four windows changed their ground ID sets, so verify endpoint labels separately. This comparison did not run the app or apply corrections.

A second architecture pass traced the new hold through [LocationHistoryReader](../../Apple/Apps/Where/WhereCore/Sources/Devices/LocationHistoryReader.swift), [scanner](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/DataIssueScanner.swift), [widget shortcut](../../Apple/Apps/Where/WhereCore/Sources/Widgets/WidgetSnapshotPublisher.swift#L116) and [live arrivals](../../Apple/Apps/Where/WhereCore/Sources/Location/RegionArrivals.swift). A late fix can change earlier days. The [projection plan](02-visit-presence.md#ownership-across-dates) covers evidence outside the requested date range and the cost of reading it.

A local comparison at the same source revision matched the previously excluded points to airborne IDs both with and without visits. Excluding visits from speed calculations alone would leave those points awaiting approval. Source inspection confirmed that [version 6](../../Apple/Apps/Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) and [archive 12](../../Apple/Apps/Where/WhereCore/Sources/Backup/BackupArchive.swift) have no distinct ground choice. No private examples are needed for implementation.

## Execution order and planning horizon

1. [01 — Flight and border evidence](01-flight-evidence.md) establishes which observations can measure motion. Verify this independently so a visit cannot determine its own eligibility.
2. [02 — Visit presence](02-visit-presence.md) uses those assessments for reversible holds and consumer refresh.
3. [02a — Portable ground decisions](02a-ground-decisions.md) verifies that saved choices and resets stay distinct across sync and backup before there is a new action.
4. [03 — Airborne presence](03-airborne-presence.md) uses the same history read to exclude airborne fixes and save deliberate exceptions.

All four are detailed now because presence, recovery and compatibility must agree before activation. Recheck each dependency at the next resume point. No later outlines.

## Shared decisions

The user selected a single rule for timed movement and a separate rule for visit visibility on 2026-12-25. Preserve raw data throughout. Phase 01 alone would still count an in-flight visit, so visit handling needs both 01 and 02.

On 2026-12-25 the user expanded the original plan beyond visits. The default for airborne fixes changes from approval after landing to immediate, reversible exclusion. The user chose a separate saved ground decision so the coordinate can follow GPS and remain identifiable in Elsewhere. This narrows the original X-01 exclusions on UI and backup changes. Keep the existing transit-day treatment for excluded fixes. A hold on an approximate visit and the removal of a fix’s region have different effects on day coverage.

## Questions and resolutions

All decisions affect readiness. Sources and integration below are dated 2026-12-25. No deferrals.

| ID | Status | Question and impact | Answer and integration |
| --- | --- | --- | --- |
| Q-01 | closed | Can visits measure motion? R-01, R-02 | User reserved speed for fixes. [Track rule](01-flight-evidence.md#one-rule-for-the-whole-track) |
| Q-02 | closed | Where must visits remain available? R-04, R-05 | Source inspection identified raw recovery, attribution and review. [Effective history](02-visit-presence.md#keeping-edits-reversible) separates them. |
| Q-03 | closed | Should border checks follow suit? R-03 | User chose both. [Border cases](01-flight-evidence.md#steps) |
| Q-04 | closed | What about manual flight edits and retention? R-04 | User clarified that visits within a flight stay raw for recovery and drop out of presence and edits automatically. [Correction policy](02-visit-presence.md#keeping-edits-reversible) |
| Q-05 | closed | When does presence resume? R-04–R-06 | User chose confirmation followed by retroactive release from the first ground fix, including taxiing. [Examples](02-visit-presence.md#which-visits-count) |
| Q-06 | closed | Wait for arrival or approval? R-07 | User chose automatic exclusion at detection and recomputation when evidence changes. [Membership](03-airborne-presence.md#which-fixes-lose-their-regions) |
| Q-07 | closed | How can a mistaken point count? R-08, R-09 | User chose a persistent per-point ground option. [Review](03-airborne-presence.md#keep-flight-review-available) |
| Q-08 | closed | What does Reset to GPS mean? R-08 | User chose automatic detection. Only an explicit ground choice counts an airborne fix. [Timeline](03-airborne-presence.md#one-point-through-a-rescan) |
| Q-09 | closed | Pin a place or store the choice separately? R-08, R-10 | User chose a separate GPS-following decision, including the necessary data and backup versions. [Compatibility](02a-ground-decisions.md#2-keep-the-new-choice-readable) |

Q-01–Q-05 closed after the initial [review](#plan-review). Q-06–Q-09 closed after review of the revised series on 2026-12-25. No decisions remain open.

## Plan review

On 2026-12-25 at `04ee60039`, an independent reader reviewed each numbered plan before the overview. Clarified the two ground times, the border example and why visits may arrive before detection. Rechecked the two timelines against the examples.

A separate technical reviewer checked both phases against the source and contracts. The first draft clipped evidence needed to validate distant flight endpoints and missed foreground confirmation of old visit support. The reviewer rechecked the endpoint and welcome paths after revision. Added the removal cutoff control and checked the model manifest. Clarified immediate widget and badge refresh versus scheduled summaries and alerts. Rechecked the revised sections, dependency order, requirement coverage, local links and suite names.

The initial review established readiness for 01 and 02. Execution requires a new request. The standalone comparisons do not verify the proposed hold, performance, simulator behavior or protocol checks. Those checks belong to implementation.

### Overflight revision

On 2026-12-25 against `b8063c579` with app source unchanged from `04ee60039`, independent readers reviewed 02 and 03, then 02a and 03 after separating the storage work. Clarified approximate visits, older recordings without a device ID and reset scope. Rechecked the examples for a hold across midnight, a fix in a gap, an offline reader and two corrected points.

An independent technical reviewer traced the series through history, storage, backup, review and display. A fix matching an inferred endpoint can lie just outside the supported day. Added recovery by exact identity on that point's date. Replaced planned reliance on bulk flight proposals in journal and intent tests and clarified the reset footer. The reviewer rechecked the revised phases, local links, suite names and four model manifests. All four phases are ready. These are planning checks only. Runtime, schema, archive, model, accessibility and performance verification remain for implementation.

## Review and delivery

[PR #825](https://github.com/kyleve/Stuff/pull/825) originally proposed [revision `d395cc73bb0c05e1254ef55c318dd21036d9a59f`](https://github.com/kyleve/Stuff/tree/d395cc73bb0c05e1254ef55c318dd21036d9a59f/Plans/2026-12-25-where-visit-flight-evidence) for 01 and 02. The same PR now proposes [revision `5dbb19180452023f89a7d2090de08a7f3c63360d`](https://github.com/kyleve/Stuff/blob/5dbb19180452023f89a7d2090de08a7f3c63360d/Plans/2026-12-25-where-visit-flight-evidence/README.md) for 01, 02, 02a and 03. Implementation has not started.
