# 03 — Show one journey on both phones

- **Status** · ready
- **Depends on** · [02 · Match recordings](02-match-recordings.md)
- **Shared context** · [One flight across recording devices](README.md)

Phone A is waiting for arrival. Phone B confirms that the flight ended. Once the same evidence reaches both phones, each eligible Locations banner should show that arrival. Resolve should identify one confirmed trip. Opening it explains which phone confirmed arrival and which still lacks enough readings. Neither phone can use B's confirmation to exclude A's points.

## Review focus

- [Keep status separate from actions](#what-can-the-traveler-edit) Could a confirmed headline offer an edit from the wrong recorder or conceal a different pending flight?
- [Refresh an open review](#what-if-the-evidence-changes) Will the headline update when group membership changes even if day totals and available edits do not?

## What changes on Locations?

Today [YearReportModel](../../Where/WhereUI/Sources/Model/YearReportModel.swift) selects only a local assessment, orders candidates by their latest GPS update and uses that timestamp for expiry. A later walk can therefore make an old wait look current.

Keep local participation as the entry condition. A journey qualifies when this installation recorded part of it and any member appears in a visible review. The local recording can be absent from that day’s review. Use the **journey's** status for its message. A journey recorded solely elsewhere stays off Locations. This narrows the [current local-only rule](../../Where/WhereUI/Sources/Resolution/AGENTS.md) to eligibility and allows a matched phone to supply the arrival.

Use one time for ranking, checking eligibility and scheduling expiration. For completed trips use the selected confirmation time. For pending trips use the latest supported travel end among members. A later routine fix, sync delivery or app launch cannot extend the window. Honor the existing per-device duration and foreground-only timer. If the evidence arrives after expiry, update Resolve and history without reviving the banner.

## What can the traveler edit?

A journey answers whether arrival is supported. The existing daily review answers what can be changed. Preserve the single day entry and its issue identity. Keep the actionable proposal prominent when one exists. Otherwise surface a genuinely unconfirmed journey ahead of a completed one. A pending member of a confirmed journey belongs in its detail.

| Illustrative recordings on one day | What the traveler sees | Available correction |
| --- | --- | --- |
| A pending and B completed on the same trip | One confirmed journey with both recordings | Only eligible B points |
| B's proposal dismissed while A is pending on that same trip | Keep the confirmed summary and eligible banner. Show A's wait in detail. | Hide the proposal. Preserve independently available point actions. |
| A and B both pending on that trip | One wait with both recordings | No flight correction |
| A pending on a different trip, B complete | Two journeys in the day's detail, including a visible wait | B's reviewed edits remain available |
| Both complete on the same trip | One completed journey | Each recording's independently eligible points |

Preserve manual day editing in every case. A confirmed journey can have zero edits. Explain uncertainty when arrival is supported but its timing is unclear. Never label another phone's observation as local.

## What if the evidence changes?

The [match lives in the scan](02-match-recordings.md#when-does-a-match-change). Opening a day or redrawing a view uses that result. Screens never look up a saved match, read raw GPS to match again or keep an independent list of matches. Use the scene’s [current scan](../../Where/WhereUI/Sources/Resolution/ResolutionSource.swift) or the same Core scanner for [standalone Resolve](../../Where/WhereUI/Sources/Resolution/ScannerResolutionSource.swift).

Replace journeys and reviews together when a new scan is accepted, even if the same completed recording, visible dates and review ID remain. For example, B's arrival may already be in history when A's matching points arrive. A's Locations banner and the open day detail must then reflect the match. If later observations disprove it, the next accepted result separates the trips. A’s banner returns to its own status if still eligible. B’s confirmed trip stays in history. Neither recording needs a repair.

A [device removal cutoff](../../Where/WhereCore/Sources/Devices/RecordingDeviceRemovalFilter.swift) preserves readings before it. Removing B after the trip therefore keeps its earlier arrival. If a late cutoff invalidates the arrival evidence itself and only A still qualifies, show A’s own status again if eligible.

When neither phone confirms arrival, recent cruise evidence takes precedence over a wait. The year scan includes observations just outside the selected year, so the phone supplying that evidence can be absent from the day's review.

For example, A’s supported travel ends seconds before midnight on December 31. B’s ends just after midnight and B is waiting. A records a nearby fix seconds later, too soon to count as another independent flight observation. That fix helps match the destination. Only B appears in the January 1 review. With January selected and both banners still eligible, A and B both show a likely flight based on A’s recent cruise. When that evidence expires, both switch to waiting without another GPS reading.

When an edit is dismissed, drop the suggestion immediately and keep any surviving review consistent with the next scan. A dismissed ready review without pending evidence stays hidden. Grouping must never recreate it. History remains available independently of dismissal.

## Steps

1. **Schedule status changes when the screens adopt grouping.** [DataIssueScanner](../../Where/WhereCore/Sources/DataResolution/DataIssueScanner.swift) currently calculates the next reassessment from published review members. Keep those deadlines. Also take the earliest future reassessment from any contributing member of a visible pending journey, including a recorder present only in the surrounding days. Keep banner expiry separate.

   A scan can start while A’s cruise evidence is fresh and finish after it expires. Today `YearReportModel.scheduleReassessment()` skips deadlines already reached. That can leave both phones showing a likely flight until another write. Have the existing foreground scheduler run a due reassessment immediately, once for that deadline, or wait until a future one. Keep the active scene, year, cancellation and request checks. No polling or second timer.
2. **Connect the existing owners.** Consume the journey collection from the same [scan](../../Where/WhereCore/Sources/DataResolution/DataIssueScanResult.swift) as each review. In [ResolveModel](../../Where/WhereUI/Sources/Resolution/ResolveModel.swift) map each recording to its journey by [assessment ID and departure time](02-match-recordings.md#steps). Use that lookup for standalone loads and optimistic dismissal. Ignore cancelled and superseded loads. Never pair older journeys with newer reviews.

   A failed standalone load can return the previous year’s result. Track which report the fallback belongs to. Show the error on failure. Keep the last coherent result alongside it only for the same report. On a year switch clear the old rows and journeys even if the new report is idle or fails.

   Use the same selection in [ResolutionIssueList](../../Where/WhereUI/Sources/Resolution/ResolutionIssueList.swift) and [FlightDayDetailView](../../Where/WhereUI/Sources/Resolution/FlightDayDetailView.swift). Show one summary per journey in detail with subordinate recording labels, statuses and evidence. Keep routes separated, including excluded points. Preserve day-local actions when a match spans midnight. In multi-recorder reviews, identify the source before a point action or Apply, even for same-second readings in [point rows](../../Where/WhereUI/Sources/Resolution/FlightReviewPointContent.swift) and [proposed edits](../../Where/WhereUI/Sources/Resolution/EditedFlightPoint.swift). Reuse historical device labels and keep one accessible button per action.
3. **Keep decisions anchored to the day.** [FlightReviewModel](../../Where/WhereUI/Sources/Resolution/FlightReviewModel.swift) must receive changed membership even if the review compares equal. Keep selection by day review ID. The model ignores changes while saving, so a newer scan can arrive unnoticed. Continue using Core's exact proposal and point actions.

   - After a stale Apply or point decision, use the latest accepted, dismissal-filtered scan for that year, even if a later scan finished first. Never install the coordinator’s unfiltered stale result directly.
   - If either write throws, still pick up a newer accepted scan for that report and show the save error. Clear invalid confirmations. Never replay an action.
   - While a necessary refresh or its replacement is pending, keep the previous summary and review together and disable stale actions. If the refresh fails, keep those safeguards and show the error. Accept the next valid scan even if only the grouping changed. If the review disappears, keep the unavailable state and manual edit path.
4. **Use the shared arrival on Locations.** Change selection and scheduling in `YearReportModel`. Pass the chosen summary and an eligible day review together to [LocationsFlightNotice](../../Where/WhereUI/Sources/Primary/LocationsFlightNotice.swift) and [FlightStatusBanner](../../Where/WhereUI/Sources/Resolution/FlightStatusBanner.swift). Prefer the latest visible supported day of that journey for navigation, with a stable tie break. Preserve per-device evidence captions. Reconcile any intervening changes from [the banner PR](https://github.com/kyleve/Stuff/pull/735).
5. **Count completed journeys once.** Refresh the calendar index when journey membership or periods change, including when `completedFlights` is equal. Feed [calendar inspection](../../Where/WhereUI/Sources/Model/CalendarDayInspection.swift), [timeline](../../Where/WhereUI/Sources/Model/PresenceJourneyItem.swift) and [journey details](../../Where/WhereUI/Sources/Primary/FlightJourneyDetails.swift) the same completed journeys. Carry journey identity and all completed periods through [day facts](../../Where/WhereUI/Sources/Primary/CalendarInspectionFacts.swift), [timeline anchors](../../Where/WhereUI/Sources/Primary/PresenceTimelineList.swift) and [rows](../../Where/WhereUI/Sources/Primary/PresenceTimelineItemRow.swift). Order events and split displayed stays by the earliest supported start among completed members. The member supplying the arrival can have a shorter flight. Use one event per journey and list distinct supported periods with gaps intact. Keep each region-day exactly once, including year boundaries. Restoration-only days add no airplane.
6. **Make the decision discoverable.** Localize journey and recording copy. Update `settings.resolution.flightBanner.footer` in the [string catalog](../../Where/WhereUI/Sources/Resources/Localizable.xcstrings) so the duration explanation no longer promises expiry from the last GPS reading. Update [WhereUI documentation](../../Where/WhereUI/README.md#flight-status-and-gps-corrections), the [preference comment](../../Where/WhereCore/Sources/Preferences/WherePreferences.swift), and the [notice rule](../../Where/WhereUI/Sources/Resolution/AGENTS.md). Follow [guidance maintenance](../../.agents/references/agent-maintenance.md), [presentation](../../Where/Guidance/presentation.md), [history](../../Where/WhereUI/Sources/Year/AGENTS.md), [building-ui](../../.agents/skills/building-ui/SKILL.md) and [UI testing](../../Where/WhereUI/Tests/AGENTS.md).

## Acceptance and verification

Run at the repository root. Add invented two-phone fixtures and exercise each phone as local. Use [running-tests](../../.agents/skills/running-tests/SKILL.md) and [snapshot validation](../../.agents/skills/running-tests/references/snapshots.md).

| Check | Expected evidence |
| --- | --- |
| `./test --only WhereCoreTests/DataIssueScannerTests` | Advance the injected clock through the December 31 member’s deadline. The shared status on January 1 changes from likely to waiting on time. B’s individual review stays waiting. Only eligible reviews contribute journeys to the live selection. |
| `./test --only WhereUITests/YearReportModelTests --only WhereUITests/ResolveModelTests --only WhereUITests/FlightReviewModelTests --only WhereUITests/FlightReviewPresentationTests` | Deliver a match and then contradictory evidence while a review is open and totals stay unchanged. Both delivery orders converge. Remote-only trips and reviews removed by dismissal stay off Locations. Verify year-end status changes. Ordinary readings cannot restart a banner. Exercise duration, expiry, removal and dismissal on mixed days. |
| Failure cases in the model suites above | Fail the first load after switching years. No older rows or journeys appear. Separately, fail each kind of write after a newer scan arrives. The new evidence and save error both appear. Check stale actions during a failed or superseded refresh. |
| Deadline case in [YearReportModelTests](../../Where/WhereUI/Tests/YearReportModelTests.swift) above | Suspend the scan after it reads the clock. Advance the shared test clock past A’s deadline, then release the read. Both eligible phones switch to waiting without another write or repeated refresh. Deactivation or a year switch prevents an old result from taking over. |
| `./test --only WhereUITests/CalendarDayInspectionTests --only WhereUITests/PresenceJourneyItemTests --only WhereUITests/PresenceTimelineListTests --only WhereCoreTests/DayAggregatorTests --only WhereCoreTests/SampleCorrectionCoordinatorTests` | Two completed recordings of one trip produce one event. Two different departures with a conflicting ID still produce two, in either input order. Preserve separate flights, supported overnight days, uncertainty, original day totals and exact edit IDs. |
| `./test --snapshots --review --only WhereUISnapshotTests/DataResolutionSettingsViewSnapshotTests --only WhereUISnapshotTests/ResolutionViewSnapshotTests --only WhereUISnapshotTests/FlightStatusBannerSnapshotTests --only WhereUISnapshotTests/FlightDayDetailViewSnapshotTests --only WhereUISnapshotTests/FlightReviewPointRowSnapshotTests --only WhereUISnapshotTests/LocationsViewSnapshotTests --only WhereUISnapshotTests/CalendarInspectionSnapshotTests --only WhereUISnapshotTests/PresenceTimelineListSnapshotTests` | Inspect matched before and after examples with the same device, theme, content and scale. Check both themes, light and dark, large text and the different-trip control. Record only intentional changes and rerun assertions. |
| Mounted simulator test with synthetic scans and a separate accessibility check | Open the same day from both Locations and Resolve using one accepted scan. Deliver a matching arrival while detail is open. Verify separate routes and same-second point labels, apply an eligible edit and reopen. Inspect spoken labels with VoiceOver on a test device when available, recording a coverage gap otherwise. Repeat with dismissal and an unrelated wait. Record what was exercised. Screenshots alone cannot prove these paths. |
| `./sync-agents`, `./sync-agents --check`, `./xcstrings --lint`, `./swiftformat --lint`, then `./test` | Guidance, catalog serialization, formatting and affected suites pass. Check localized text in the rendered UI. |

## Recovery

If a rescan changes membership mid-edit, discard stale presentation selections and reload the same review ID. Never replay the action automatically. If surfaces disagree, compare the accepted scan revision and group IDs at each consumer. Revert incomplete presentation changes together if needed. Phase 02's read-only output can remain unused.

## Scope and decisions

- [US-01 through US-03](README.md#user-stories) · [R-03 through R-06](README.md#requirements) cover agreement, evidence and safe edits. [X-01 through X-05](README.md#not-required-and-explicitly-avoided) apply. No banner for unrelated remote travel.
- December 18, 2026 · The owner chose a shared arrival banner on both participating phones. [Q-01, Q-03 and Q-05](README.md#questions-and-resolutions) keep display and edits tied to the same scan while preserving each recording’s authority.

## Progress and execution record

- [ ] Integrate shared summaries, live notices and completed history.
- [ ] Verify behavior, accessibility, snapshots, guidance and correction safety.
- [ ] Review and publish with evidence.

No implementation or acceptance checks yet.

## Resume point

After an execution request and verified phase 02, inspect the actual group output and current banner code. Start with the mounted two-phone scenario. Record the revision, results, limitations and delivery link here.
