# 03 — Stop counting places flown over

- Status: ready
- Depends on: [02a — Preserve a ground choice across sync and backup](02a-ground-decisions.md)
- Shared context: [Overview](README.md)

## Deliverable

A traveler can fly over a region without visiting it. Today the region can count until the traveler accepts a correction after landing. Remove that approval step. As soon as Where identifies a particular location fix as airborne, keep it on the flight path and leave its region out of presence. A traveler who was on the ground can choose **Count as ground** on that point, even while arrival is pending.

## One point through a rescan

In this illustrative day, a ground fix supports A and a second fix is the only evidence for B. Each row follows the previous row. The flight detector always sees the original fixes.

| Event | Regions counted | Why |
| --- | --- | --- |
| Before detection | A, B | Ordinary GPS attribution |
| Flight detected, B fix identified as airborne | **A** | No approval or saved edit |
| Count as ground on that fix | **A, B** | One saved choice |
| Arrival confirmed and history rescanned | A, B | Ground choice survives |
| Reset to GPS for the day | **A** | Automatic detection resumes |
| Later evidence withdraws the airborne classification | **A, B** | GPS counts again |

For another example, suppose two airborne fixes have saved ground choices. **Use automatic detection** on the first removes only its exception. **Reset to GPS** for the day removes both choices along with the day's other corrections and manual entry.

A separate ground observation in B would keep B throughout. With only airborne fixes the day remains logged as transit with no regions, just like today's accepted exclusions.

An iOS visit is a stop report with an approximate time. Where sets it aside during travel until timed location fixes confirm a stop. While held, the visit adds no logged day and has no point action. A saved ground choice never confirms landing or releases visits.

## Review focus

- [Which fixes lose their regions?](#which-fixes-lose-their-regions) Could the rule remove a real ground stop in an observation gap?
- [Keep flight review available](#keep-flight-review-available) Can dismissing a border correction hide the way to undo a flight mistake?

## Which fixes lose their regions?

Use the [shared history read](02-visit-presence.md#ownership-across-dates) after device removal filtering and before clipping to the requested dates. Index each [FlightAssessment](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightAssessment.swift) by recording source and its exact `airborneSampleIDs`. Apply to timed fixes in `flightLikely`, `awaitingArrival` and completed assessments, including uncertain arrivals. This includes an inferred endpoint only when the analyzer accepted its identity as airborne.

Flight times alone never remove a fix. Protect ground evidence, taxiing, unknown points in gaps, displacement alone and other devices. Evaluate older fixes with no device ID together on their own track. Apply the same rule there. Check conflicting raw identities across the assessment input before withholding visits or clipping history. Leave conflicting identities out of automation and edits. Identical copies of one ID share a decision. Distinct IDs at one timestamp each need their own evidence.

For example, take two unedited fixes from the same device during one trip. A fix over B supported by cruise observations loses B. A lone fix in C inside a gap between supported legs still counts for C. Both remain visible on the path.

For each eligible fix, resolve the winning revision once. The automatic rule changes effective attribution only. Preserve every stored observation and revision.

| Latest choice | Identified as airborne | Otherwise |
| --- | --- | --- |
| None or reset | Empty regions | GPS |
| Explicit exclusion, including an old accepted flight edit | Empty regions | Empty regions |
| Replacement regions, including a border correction | Empty regions | Saved regions |
| Count as ground | GPS | GPS |

Only a deliberate ground choice overrides airborne classification. A replacement remains available if the classification changes. Choosing a new action supersedes the earlier choice on that ID. Respect authoritative days, additive manual support and ordinary attribution on all other points.

GPS means resolving the coordinate against the current tracked regions. [Plan 02a](02a-ground-decisions.md#what-survives-an-upgrade) keeps this choice distinct from both reset and a fixed replacement so Elsewhere can still name an untracked place.

## Keep flight review available

[SampleCorrectionAssessment](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/SampleCorrectionAssessment.swift) currently combines edits for a day. A border suggestion can end up labeled as a flight correction. Dismissing that suggestion can then hide a completed flight's point actions.

Publish an informational flight review under `.flightDay` and any eligible border proposal separately under `.borderDrift`. A pending flight still blocks border proposals on its day. Keep the existing safeguards against overlapping whole-day jump suggestions. A flight alone contributes no issue, badge, notification or bulk Apply. Preserve pending and completed flight details, historical indicators, device labels and the raw route. Dismissing or applying a border proposal leaves the flight accessible. Old flight dismissals remain decodable and cannot hide it.

## Steps

Use [WhereCore](../../Apple/Apps/Where/WhereCore) and [WhereUI](../../Apple/Apps/Where/WhereUI) paths below. Follow the [Core](../../Apple/Apps/Where/WhereCore/AGENTS.md), [backup](../../Apple/Apps/Where/WhereCore/Sources/Backup/AGENTS.md), [resolution](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/AGENTS.md), [UI](../../Apple/Apps/Where/WhereUI/Sources/Resolution/AGENTS.md) and [test](../../Apple/Apps/Where/WhereCore/Tests/AGENTS.md) contracts. Activate presence and recovery in one verified commit. Ship with 02a.

### Derive presence from the shared assessment

In `LocationHistoryReader` apply the table on every projection, including imported history. Keep the effective entry with empty regions for transit. Carry the reason and winning choice into `SampleCorrectionPoint` so the UI never infers an action from an empty set. Reuse 02's evidence, refresh and conflict paths. Recompute without writing on detection, changed membership or retraction. Verify capture and `RegionArrivals` support against the same exclusions, including saved cards, foreground confirmation and retry drains. Do not replay a historical release as a welcome.

### Keep correction review and display consistent

Replace completed-flight bulk exclusions with the separate reviews above in `SampleCorrectionAssessment`, `GPSCorrectionReview` and `DataIssueScanner`. Use review IDs for lookup, refresh and dismissal throughout Core and Resolve. Keep flight evidence for guarded border Apply even when the border row has no flight presentation. Never use airborne fixes as border targets or neighbors, even with a ground choice.

A pair of fixes matching the same inferred endpoint can straddle midnight. The earlier point can fall just before the first supported interval. Include the owning assessment in the read and review for each airborne point's local day, even across New Year. Match the source and ID for the new actions independently of interval bounds. Keep existing supported intervals for historical indicators.

In `FlightPointCorrectionAssessment` offer **Count as ground** for a supported airborne fix, including a previously excluded one. Offer **Use automatic detection** for a saved ground choice on that flight. These are the only new pending actions. For other completed points preserve existing inclusion and restoration bounds, including restoration-only days. Keep held visits, conflicting identities and authoritative days protected. When a flight disappears the choice persists, and day reset remains available.

Preview the resulting regions through the same rules, including duplicate copies and manual support. In `SampleCorrectionCoordinator` reassess the exact action and full evidence inside `perform(expectedDataGenerationID:)`. Return a refreshed review on stale input without writing. Write one newer decision with `nextUpdatedAt` for the selected ID. Both returning to automatic and day Reset to GPS write automatic decisions. Keep manual reset atomic and run normal post-commit reconciliation.

Update `FlightReviewModel`, point rows, confirmations, flight banners and Resolve in the same activation. Keep the review open, discard stale confirmations and describe automatic exclusion, saved ground and pending arrival independently. Use localized strings, one accessible button per actionable point and the recorded coordinate. Update the Core and UI resolution contracts for pending recovery and independent notices. Update the day reset footer in `DayRelabelView` to explain that automatic flight detection resumes. Adjust demo issue expectations, preview fixtures and affected snapshots with the change.

## Acceptance and verification

From the repository root use [running-tests](../../.agents/skills/running-tests/SKILL.md) and [building-ui](../../.agents/skills/building-ui/SKILL.md). Use synthetic histories, a fixed clock and existing in-memory and on-disk harnesses.

- **R-05–R-08.** Repeat [02's integration checks](02-visit-presence.md#acceptance-and-verification) and performance comparisons with automatic exclusions. Use `FlightTrajectoryFixtures.turningFlight()` truncated before ground confirmation and then complete it. Compare the same fix IDs through the timeline and decision table. Verify transit-only days, same-region ground support, uncertain arrivals, gaps, endpoint inference, duplicates, conflicts outside the day, device cutoffs and cross-year retraction. Check raw samples and revision counts before and after rescans. In `ElsewhereResolverTests` verify a ground override in Other resolves to a named place and follows changed tracking. Confirm consistent day, year, map, widget, intent, reminder, summary and live support.
- **R-08, R-09.** Run `./test --only WhereCoreTests/SampleCorrectionAssessmentTests --only WhereCoreTests/FlightPointCorrectionAssessmentTests --only WhereCoreTests/SampleCorrectionCoordinatorTests --only WhereCoreTests/DataIssueScannerTests --only WhereCoreTests/GPSCorrectionReviewTests --only WhereCoreTests/DemoDataBuilderTests`. Exercise pending, completed and mixed flights. Verify an old exclusion, explicit ground, point reversal, independent border dismissal and stale evidence or generation during confirmation. Exercise both actions on the earlier of two inferred endpoint fixes straddling New Year. Keep the preceding day out of the flight indicator when it has no supported interval. Compare predicted and committed totals. Only the selected ID changes on a point action.
- **R-08.** Run `./test --only WhereCoreTests/DayJournalTests --only WhereCoreTests/ElsewhereResolverTests --only WhereCoreTests/WhereServicesForIntentsSharingTests`. Replace the old bulk flight proposal in the journal reset test with a saved ground choice and a manual overlay. Exercise both single and multi-day reset. Verify all GPS IDs receive newer automatic revisions, raw history survives, the manual overlay clears and a delayed prior choice cannot revive an airborne region. Replace the intent test’s bulk proposal with independently expected totals for automatic exclusion, ground choice and a later same-day ground fix. Retain map and widget assertions.
- **R-09.** Run `./test --only WhereUITests/FlightReviewModelTests --only WhereUITests/FlightReviewPresentationTests --only WhereUITests/ResolveModelTests --only WhereUITests/ResolutionViewTests --only WhereUITests/LocationsFlightNoticeTests`. Check review access after dismissal, no flight Apply or actionable count, stale confirmation and accessible labels. Run `./test --snapshots --review --record never --only WhereUISnapshotTests/FlightDayDetailViewSnapshotTests --only WhereUISnapshotTests/FlightReviewPointRowSnapshotTests --only WhereUISnapshotTests/ResolutionViewSnapshotTests --only WhereUISnapshotTests/FlightStatusBannerSnapshotTests --only WhereUISnapshotTests/DayRelabelViewSnapshotTests`. Inspect light, dark and accessibility panels. Record intentional changes separately and reassert. Exercise both point actions with VoiceOver.
- **Series.** Scope 01 and 02's unchanged-format checks to their commits. At integration verify only the planned version and resolution changes. Run `./sync-agents` and `./sync-agents --check` after guidance edits, `./xcstrings --lint`, `./swiftformat --lint`, `./test --architecture-only` and `./test`. Review the complete series before delivery.

## Recovery

Keep the last green commit and follow [02a recovery](02a-ground-decisions.md#recovery) for versioned data. Stop activation if presence changes without an accessible way to correct the point. For an interrupted correction, reload durable state and revalidate before retrying.

## User stories and requirements

[US-02 and US-03](README.md#user-stories) map to [R-05–R-09](README.md#requirements) through the timeline, reset and review tests. [X-01–X-03](README.md#not-required-and-explicitly-avoided) apply.

## Decisions and revisions

[Q-06–Q-09](README.md#questions-and-resolutions) added automatic airborne attribution and reversible point decisions on 2026-12-25. The [shared decisions](README.md#shared-decisions) explain the change in scope.

## Progress

- [ ] Activate automatic presence and reversible review together.
- [ ] Reassess, review and publish the series.

## Execution record

Not started.

## Resume point

Await implementation authorization and verified 02a. Check the shared projection and portable decision tests before activating automatic exclusion.

## Outcome

Not started.
