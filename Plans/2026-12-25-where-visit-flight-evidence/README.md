# Use location fixes to recognize flights and exclude overflown regions

A traveler can see “Arrival time uncertain” even after their phone recorded a clear stop. iOS can associate the place where they stopped with an approximate time while they were still taxiing. Where reads the distance from the previous location as movement over those few seconds. That apparent burst of speed disqualifies the stop.

The traveler should see the same flight with or without the visit. Where should keep the original visit and hold it out of day totals and flight edits until fixes establish whether it occurred after travel. The first reliable ground observation can include taxiing. It establishes neither touchdown nor gate time.

A fix recorded over a region can also add that region to the day until the traveler approves a correction. Where should exclude airborne points automatically, even before arrival is known. Keep the flight path available so the traveler can count a mistaken point as ground.

A traveler using Where on a second device should see which phone recorded a flight, even while arrival is pending. Sync detected flights alongside GPS observations. If a flight reaches the tablet first, keep it until the tablet can check the phone's fixes. Only locally supported flights can appear in review, change totals or enable an edit.

## Planning checkpoint

- 2026-12-25 at `04ee60039`. The user requested a plan only after investigating a taxiing flight. [STU-410](https://linear.app/kve/issue/STU-410) owns the work.
- 2026-12-25, revision of `3e2ea3bee` for [PR #825](https://github.com/kyleve/Stuff/pull/825). At the user’s request, all four phases now open with a list of outcomes using the [format proposed in PR #826](https://github.com/kyleve/Stuff/pull/826). Review is complete. All four phases remain ready. Await an implementation request, then [start with 01](01-flight-evidence.md#resume-point).

## User stories

- **US-01** As a traveler, I want a later visit report to leave a well-supported flight arrival intact when I reopen Where.
- **US-02** As someone reviewing my locations, I want to keep the places I visited and control which points I correct.
- **US-03** As a traveler, I want to fly over a place without adding it to my totals or approving a cleanup after landing.
- **US-04** As someone using Where on two devices, I want to find the same flights and recording device once both have synced, without waiting for my entire travel history to be analyzed every time I open a day.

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
| R-11 | US-04 | Sync queryable pending and completed flights with their recording device. With equal evidence, settings and evaluation time, both devices agree even after out-of-order imports, corrections or removal. | [02](02-visit-presence.md), [02a](02a-ground-decisions.md), [03](03-airborne-presence.md) |
| R-12 | US-04 | Reuse verified history. Start new analysis with 24 hours and extend for unresolved flights, prior support and changed or unchecked data. Match full replay without a full scan on each read. | [02](02-visit-presence.md) |

## Not required and explicitly avoided

- **X-01** No new capture mode, screen, precise landing estimate, cross-device matching or in-app backup migration. Limit persistence and UI changes to the synced flight table, its validation and consumers, point decisions, review and compatibility. [PR #739](https://github.com/kyleve/Stuff/pull/739) addresses separate journey grouping.
- **X-02** Do not rewrite observations, change GPS provenance, relax accuracy, timing or speed limits, skip genuine dense fixes or infer arrival from silence.
- **X-03** Keep personal recordings and identifiers out of the repository, issue and PR. Use the synthetic example and existing test resources.
- **X-04** No separate local-only flight table, synced clock ticks or timeout that silently ends a flight. Never let a derived row overwrite a fix or a user decision.

## Discovery

[CoreLocationSource](../../Apple/Apps/Where/WhereCore/Sources/Location/CoreLocationSource.swift#L426-L458) saves the visit coordinate and prefers its arrival date, with fallbacks for missing times. [Apple describes that date as approximate](https://developer.apple.com/documentation/corelocation/clvisit/arrivaldate). The [accuracy radius](https://developer.apple.com/documentation/corelocation/clvisit/horizontalaccuracy) describes the coordinate. A small radius cannot tell us when the phone occupied that spot.

[SampleSource.isGPS](../../Apple/Apps/Where/WhereCore/Sources/Location/LocationSample.swift) correctly includes visits and fixes. [FlightTrajectoryAnalyzer](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightTrajectoryAnalyzer.swift#L76-L125) uses that same distinction to decide which timestamps can measure motion. Even a visit too close in time to form an independent observation survives in the list checked by [FlightGroundInference](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightGroundInference.swift). If the first acceptable stop begins more than 30 minutes after supported travel, Where marks the timing uncertain.

Independent architecture review traced a second failure with a pair-by-pair exception. Inserting a visit between two contradictory fixes would suppress both comparisons. [Select fixes before building the track](01-flight-evidence.md#one-rule-for-the-whole-track) so those fixes remain neighbors. No separate groundwork is needed. [RegionStopEvidence](../../Apple/Apps/Where/WhereCore/Sources/Location/RegionStopEvidence.swift#L77-L123) already handles live visits separately and can keep its own corroboration rules.

An independent review of the overflight revision traced the existing bulk correction through [assessment](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/SampleCorrectionAssessment.swift) and [dismissal](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/GPSCorrectionReview.swift). Combining border and flight edits can hide recovery when a border proposal is dismissed. [Separate reviews](03-airborne-presence.md#keep-flight-review-available) preserve that access. The existing revision format also conflates returning to GPS with a possible ground override. [Extend the decision](02a-ground-decisions.md#what-survives-an-upgrade) before activating the new default.

Today [the scanner](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/DataIssueScanner.swift) keeps a year-specific result in memory. The [store](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L625-L644) has no flight table. A late fix can change a departure ID or invalidate a neighboring arrival. Independent architecture review found that an imported row, the last sample timestamp and a change notification each fail to establish which evidence was checked. [Phase 02](02-visit-presence.md#when-a-flight-syncs-before-its-fixes) separates the shared result from each reader's verification of its inputs.

## Research and evidence

On 2026-12-25 a local Swift replay used the current inference sources at `04ee60039` with a minimal sample decoder. Removing the conflicting visit records from the input restored an earlier stop in the reported case. That isolates the trigger. The actual cause of the discrepancy on the device remains unknown.

The [synthetic comparison](01-flight-evidence.md#the-same-stop-with-three-inputs) reproduced the failure without private data. Across all five [recorded windows](../../Apple/Apps/Where/WhereCore/Tests/Fixtures/Flights), replaying the current analyzer first with all observations and then with fixes alone kept one completed flight per window with identical arrival and confirmation times. In legacy mixed sampling, the airborne count fell from 17 to 15. Both removed IDs were visits. Four windows changed their ground ID sets, so verify endpoint labels separately. This comparison did not run the app or apply corrections.

A second architecture pass traced the new hold through [LocationHistoryReader](../../Apple/Apps/Where/WhereCore/Sources/Devices/LocationHistoryReader.swift), [scanner](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/DataIssueScanner.swift), [widget shortcut](../../Apple/Apps/Where/WhereCore/Sources/Widgets/WidgetSnapshotPublisher.swift#L116) and [live arrivals](../../Apple/Apps/Where/WhereCore/Sources/Location/RegionArrivals.swift). A late fix can change earlier days. The [projection plan](02-visit-presence.md#ownership-across-dates) covers evidence outside the requested date range and the cost of reading it.

A local comparison at the same source revision matched the previously excluded points to airborne IDs both with and without visits. Excluding visits from speed calculations alone would leave those points awaiting approval. Source inspection confirmed that [version 6](../../Apple/Apps/Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) and [archive 12](../../Apple/Apps/Where/WhereCore/Sources/Backup/BackupArchive.swift) have no distinct ground choice. No private examples are needed for implementation.

### Why start with 24 hours?

On 2026-12-25, standalone Swift replays of the analyzer at `04ee60039` showed that [a sparse trip](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightDisplacementInference.swift) can require 19 hours of fixes. The [policy](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/GPSCorrectionPolicy.swift) allows 18 hours between endpoints and 30 minutes of support on either side. Removing the first support fix lost the flight. Moving confirmation to day five defeated both 24- and 72-hour cuts. A local replay with fixes alone reproduced the assessed flights at confirmation with 24 hours of context. That limited sample gives no universal bound.

An optimized Swift 6.4.2 Mac replay of a synthetic five-year history took a median 1,064 ms for the analyzer alone across five runs. It used 246,294 fixes, one `turningFlight()` every 14 days and ten-minute fixes on other days. The [day query](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ReportReader.swift#L204-L222) budgets 500 ms including storage. Separate on-disk SwiftData probes with synthetic input measured about 410 ms to load 29,665 fixes and 4 ms for the latest day in that store. Looking up one pending row in a small illustrative table took under 1 ms. These probes omit validation, maintenance, CloudKit and the iPhone UI. Repeat the [end-to-end checks](02-visit-presence.md#performance-and-parity) before activation.

### Why the save order matters

On 2026-12-25 a standalone Swift 6.4.2 test created two on-disk SwiftData stores without CloudKit. In the first, save two synthetic fixes for Wednesday 08:50 and 09:00 and a pending flight. Encode the history position, then insert a Monday 09:00 fix and reopen with the flight untouched. The last 24 hours returned only the two Wednesday fixes. Reading transactions after the saved position found the one late fix. The two stores' first transaction numbers matched, but their store identifiers and tokens differed.

This checks the proposed [progress marker](02-visit-presence.md#why-keep-a-checkpoint-on-this-device) against a late insert and a different store. It does not exercise Where, sync, token expiry or a transition between flight states. The marker is for ongoing recovery even on a fresh import.

The same review exposed another ordering risk. In a standalone Swift replay at `04ee60039`, reversing two conflicting fixes tied on ID, time and accuracy changed the result from one flight to none. An exact duplicate preserved the flight. Reversing two nearby conflicting fixes also changed a ground episode count from one to zero with the same anchors. [02's parity checks](02-visit-presence.md#performance-and-parity) give both synthetic inputs. These comparisons show why a conflict must neither establish travel nor hide a veto.

Apple documents [concurrent sync and schema restrictions](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices) and [history tokens and expiry](https://developer.apple.com/documentation/swiftdata/fetching-and-filtering-time-based-model-changes). Where already [checks history inside snapshots](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L793-L846). Test the new table with duplicates and independently delivered changes. Treat a missing or expired history token as a reason to recheck coverage.

## Execution order and planning horizon

1. [01 — Flight and border evidence](01-flight-evidence.md) establishes which observations can measure motion. Verify this independently so a visit cannot determine its own eligibility.
2. [02 — Synced flights and visit presence](02-visit-presence.md) adds the per-device table, verifies incremental reads against full replay and then activates reversible holds and refresh.
3. [02a — Portable ground decisions](02a-ground-decisions.md) verifies that saved choices and resets stay distinct across sync and backup before there is a new action.
4. [03 — Airborne presence](03-airborne-presence.md) uses the same history read to exclude airborne fixes and save deliberate exceptions.

All four are detailed now because presence, recovery and compatibility must agree before activation. Recheck each dependency at the next resume point. No later outlines.

## Shared decisions

The user selected a single rule for timed movement and a separate rule for visit visibility on 2026-12-25. Preserve raw data throughout. Phase 01 alone would still count an in-flight visit, so visit handling needs both 01 and 02.

On 2026-12-25 the user expanded the original plan beyond visits. The default for airborne fixes changes from approval after landing to immediate, reversible exclusion. The user chose a separate saved ground decision so the coordinate can follow GPS and remain identifiable in Elsewhere. This narrows the original X-01 exclusions on UI and backup changes. Keep the existing transit-day treatment for excluded fixes. A hold on an approximate visit and the removal of a fix’s region have different effects on day coverage.

On 2026-12-25 the user chose a synced table over the proposed device-only store. The [table and its state](02-visit-presence.md#what-syncs) are derived from timed fixes on the original recorder. This replaces the full-history read on each projection in the [previous revision](https://github.com/kyleve/Stuff/blob/5dbb19180452023f89a7d2090de08a7f3c63360d/Plans/2026-12-25-where-visit-flight-evidence/02-visit-presence.md). Full replay remains the reference and recovery path.

Ship 02 through 03 together. Include the additive flight schema and ground marker in the same schema review and use the single [02a compatibility rollout](02a-ground-decisions.md#2-keep-the-new-choice-readable). The proposed archive stores the original observations and deliberate edits. Rebuild the flight table after import so a restored detection never outranks the receiving store's evidence.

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
| Q-10 | closed | How should 02 make pending and completed flights queryable? R-05, R-11 | The user chose [synced flights with recording device identity](02-visit-presence.md#what-syncs), replacing a proposed local-only table. |
| Q-11 | closed | How far back should 02 read? R-04, R-05, R-12 | The user accepted [a 24-hour initial window](02-visit-presence.md#how-far-back-to-read) with extension for earlier evidence, unprocessed history and late changes. Full replay supplies the comparison. |
| Q-12 | closed | Can a clean import remove the need for local progress? R-11, R-12 | The user offered a fresh import to avoid compatibility work. An interrupted save or a late fix can still occur afterward. [One disposable marker](02-visit-presence.md#why-keep-a-checkpoint-on-this-device) lets each installation resume safely. No migration for this marker. |

Q-01–Q-05 closed after the initial review, Q-06–Q-09 after the overflight revision and Q-10–Q-12 after the synced flight revision. No unresolved product decisions.

## Plan review

On 2026-12-25 at `04ee60039`, an independent reader reviewed each numbered plan before the overview. Clarified the two ground times, the border example and why visits may arrive before detection. Rechecked the two timelines against the examples.

A separate technical reviewer checked both phases against the source and contracts. The first draft clipped evidence needed to validate distant flight endpoints and missed foreground confirmation of old visit support. The reviewer rechecked the endpoint and welcome paths after revision. Added the removal cutoff control and checked the model manifest. Clarified immediate widget and badge refresh versus scheduled summaries and alerts. Rechecked the revised sections, dependency order, requirement coverage, local links and suite names.

The initial review established readiness for 01 and 02. Execution requires a new request. The standalone comparisons do not verify the proposed hold, performance, simulator behavior or protocol checks. Those checks belong to implementation.

### Overflight revision

On 2026-12-25 against `b8063c579` with app source unchanged from `04ee60039`, independent readers reviewed 02 and 03, then 02a and 03 after separating the storage work. Clarified approximate visits, older recordings without a device ID and reset scope. Rechecked the examples for a hold across midnight, a fix in a gap, an offline reader and two corrected points.

An independent technical reviewer traced the series through history, storage, backup, review and display. A fix matching an inferred endpoint can lie just outside the supported day. Added recovery by exact identity on that point's date. Replaced planned reliance on bulk flight proposals in journal and intent tests and clarified the reset footer. The reviewer rechecked the revised phases, local links, suite names and four model manifests. This established readiness for that revision only. Runtime, schema, archive, model, accessibility and performance verification remain for implementation.

### Synced flights revision

On 2026-12-25 at `7ad4b5f7f`, with app source unchanged from `04ee60039`, an independent reader reviewed 02, 02a and 03 before the overview. Clarified what a tablet can show with only a flight row, why an offline installation may misread a new choice and when held visits return. Added a four-day example. The reader rechecked these passages and the conflict and recovery examples.

Independent correctness and lifecycle reviewers traced the four phases through storage, sync, inference, recovery and display. A retired publisher could force repeated full replays. Added rejection of stale copies across launches and reuse after a failed repair. Reproduced order-dependent conflicts and specified checks before inference. Covered upcoming evidence without a save and overlapping badge and widget writes.

Rechecked the revised paths, phase dependencies, local links, suite names and five existing protocol manifests. This establishes planning readiness only. The proposed implementation, model checks, CloudKit mirroring, archive, accessibility and device timings remain unverified.

### Phase summaries

On 2026-12-25 the author checked all four summaries against the decisions and examples at `3e2ea3bee`, including the first ground fix, the 24-hour starting window and the split between saving and offering a ground choice. Verified all 18 summary links and compared the phase bodies byte for byte. Scope, acceptance checks and prior validation limits are unchanged.

## Review and delivery

[PR #825](https://github.com/kyleve/Stuff/pull/825) originally proposed [revision `d395cc73bb0c05e1254ef55c318dd21036d9a59f`](https://github.com/kyleve/Stuff/tree/d395cc73bb0c05e1254ef55c318dd21036d9a59f/Plans/2026-12-25-where-visit-flight-evidence) for 01 and 02. The overflight revision [`5dbb19180452023f89a7d2090de08a7f3c63360d`](https://github.com/kyleve/Stuff/blob/5dbb19180452023f89a7d2090de08a7f3c63360d/Plans/2026-12-25-where-visit-flight-evidence/README.md) expanded it to 01, 02, 02a and 03.

The synced flights revision [`d2faaea6af46f3010b3c7e31a8ea10d1be7eee45`](https://github.com/kyleve/Stuff/blob/d2faaea6af46f3010b3c7e31a8ea10d1be7eee45/Plans/2026-12-25-where-visit-flight-evidence/README.md) added the flight table and adaptive history reads to 02.

[PR #825](https://github.com/kyleve/Stuff/pull/825) now proposes [revision `58687de0562de69217a7d8f40439e84828674a35`](https://github.com/kyleve/Stuff/blob/58687de0562de69217a7d8f40439e84828674a35/Plans/2026-12-25-where-visit-flight-evidence/README.md) for 01, 02, 02a and 03. It adds the phase summaries. Implementation has not started.
