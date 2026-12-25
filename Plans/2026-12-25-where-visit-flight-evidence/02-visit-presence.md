# 02 — Hold visits until fixes confirm the stop

- Status: ready
- Depends on: [01 — Use location fixes for flight and border speeds](01-flight-evidence.md)
- Shared context: [Overview](README.md)

## Deliverable

An iOS visit reports a stop with an approximate time. A location fix records where the phone was at a particular time. A visit during a flight should add neither a place to the calendar nor a point to edit in Resolve. Keep the original record for recovery. Once the device confirms a stop, count eligible visits back to the first ground fix. That can include a visit during taxiing.

## Which visits count?

In this illustrative example Where later identifies minute 15 as the start of the flight. Initially some fixes have yet to sync, so visits may be visible before Where detects the trip. Its first ground fix is at 130 and the stop is confirmed at 140. Read down a column to see one snapshot. Read across to see how the same visit changes.

| Visit time | Before flight detection | Flight pending at 139 | Stop confirmed at 140 |
| --- | --- | --- | --- |
| 14, before departure | Counts | Counts | Counts |
| 15 or 80, during travel | Counts | Held | Held |
| 130, first ground fix | Counts | Held | **Counts** |
| 131, while taxiing | Counts | Held | **Counts** |

Counts means ordinary attribution rules apply, including prior corrections. A visit delivered tomorrow produces the same result as one already on disk. If revised evidence removes the flight, even the minute 80 visit returns to ordinary attribution. If it moves the first ground fix later, the hold expands again.

## Review focus

- [Ownership across dates](#ownership-across-dates) Can a day map and a year report disagree when a stop takes days to confirm?
- [Keeping edits reversible](#keeping-edits-reversible) Could a derived hold look like a user correction or make a conflicting identity editable?

## Ownership across dates

Derive the hold per recording source from the fix-only assessments in 01. Start inclusively at `startedAt`. A completed flight ends the hold exclusively at `arrival.firstGroundAt`, even if the arrival timing is uncertain. Only confirmation unlocks that boundary. A pending flight holds through the evaluation time, including gaps after its last fix. A later flight on that track takes over at its start, so a stale pending flight cannot shadow a later confirmed stop. Use the most recent start at or before the visit. Separate legacy samples from identified installations.

No age limit, midnight, silence or app restart releases a visit. An unresolved flight can hold visits for days. This does not extend flight indicators, add supported intervals or make gaps correctable. Other devices, manual assertions and evidence retain their own rules. [Plan 03](03-airborne-presence.md) handles airborne fixes by identity. Until detection, visits may count provisionally.

For example, a Sunday departure with no confirmed arrival can hold a Monday visit. If the same device detects a new flight on Tuesday and confirms a stop at noon, a Tuesday afternoon visit can count. The Monday visit stays held unless evidence changes.

A day query can miss yesterday's flight. Even the scanner's 24-hour padding can miss an older unresolved departure. [LocationHistoryReader](../../Apple/Apps/Where/WhereCore/Sources/Devices/LocationHistoryReader.swift) must derive the same answer independently of the requested display interval. Filtering at ingestion would miss delayed detection, imports and changes to evidence.

## Keeping edits reversible

[Day aggregation](../../Apple/Apps/Where/WhereCore/Sources/Days/DayAggregator.swift) counts an empty region set as a logged transit day. [Flight point review](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/FlightPointCorrectionAssessment.swift) interprets it as a possible Restore GPS action. Omit held visits from effective entries altogether. Keep the raw observations, winning revisions and conflicts available separately. Never create an exclusion revision to implement a hold.

A day with only held visits remains unlogged. A separately reviewed transit day still counts. A held point offers no action. When released it follows existing corrections, including reset tombstones. Keep day-level and explicit reset paths intact. A visit cannot be newly included as an in-flight point, even at the inclusive end used for manual fix actions. Preserve restoration of actual earlier exclusions where the existing review permits it and the visit is visible.

## Steps

Use [WhereCore](../../Apple/Apps/Where/WhereCore) paths below. Follow the [device](../../Apple/Apps/Where/WhereCore/Sources/Devices/AGENTS.md), [location](../../Apple/Apps/Where/WhereCore/Sources/Location/AGENTS.md), [resolution](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/AGENTS.md), [day](../../Apple/Apps/Where/WhereCore/Sources/Days/AGENTS.md) and [test](../../Apple/Apps/Where/WhereCore/Tests/AGENTS.md) contracts. Keep each commit green.

### 1. Derive visit eligibility from a single snapshot

Add a pure internal decision beside `FlightAssessment` under `Sources/DataResolution/Flights`. Give it ordered assessments, a visit's source and timestamp, and the read cutoff. Walk ordered visits and flights per device or binary-search the last start. Test the table, exact boundaries, sparse flights, multiple flights, conflicting evidence and a pending flight followed by a completed one. No persisted flag, timer or background job.

Prepare one removal-filtered input in `LocationHistoryReader` inside the existing `readSnapshot`. For a correctness baseline, use the ordinary `store.samples(in:)` over the timeline from distant past through the later of the requested end and the evaluation instant (include fixes exactly at that instant). Preserve the normal read's handling of corrupt rows. The strict backup export read has different semantics. Analyze fixes through the evaluation instant once. For ordinary history reads, clip rows to the requested half-open interval before fetching revisions or attributing regions. Only scans and review reads also need the endpoint evidence below.

Carry the result to `Reporting/ReportReader` as one value containing the requested history and relevant assessments. Add an explicit evaluation time to the projected read. Pass the injected clock from `WhereServices` to report reads, use `WidgetDataReader.snapshot(asOf:)`'s date, and pass the scanner's captured date or coordinator's single read time through `dataIssueReads`. Update constructors and test helpers together. Preserve the raw `samples(in:)` contract. Make test builders use the same assessment path so omitting flights cannot silently produce an empty scan. No fresh clock lookup inside inference.

Move the analyzer call out of `SampleCorrectionAssessment.assess` into this shared read. Carry flights in `DataIssueReads`. Keep the existing report year and adjacent review context when selecting assessments by overlapping observation, travel or restoration bounds. An old pending hold alone must not publish an unrelated flight. Scanner and guarded Apply must consume the same decision path. Keep this first commit behavior-preserving for visit presence. Compare scan results before activation, isolating newly available cross-year evidence from any unexpected changes.

#### When the other endpoint lies outside the scan

`GPSCorrectionReview.endpointRegions` uses effective attribution at departure and on the ground. For relevant flights, collect the departure and ground IDs before clipping. Resolve their rows, conflicts and revisions in the same snapshot, including matches beyond the normal padding. Keep extra rows separate from day buckets, edits and totals. Bind only the relevant flights' endpoint evidence into `SampleCorrectionProposal.Evidence` so a correction to a distant endpoint that changes the displayed review invalidates both bulk and single-point Apply. Test a cross-year trip with an endpoint beyond 24 hours, verify the label and change its attribution before Apply. Both paths must return stale without writing.

### 2. Apply the hold and refresh its consumers together

- In `Devices/LocationHistoryProjection`, preserve all in-range rows after device cutoffs and their revisions for raw evidence and equality. Expose effective `samples` without held visits. Retain the distinction through context slicing in `SampleCorrectionAssessment`. Compute conflicting identities before withholding, including a visit sharing an ID with a fix. Never suppress a fix by ID alone. Use effective entries for day aggregation, locations, Elsewhere, review points, contributions and edits. Keep the raw backup unchanged.
- In `FlightPointCorrectionAssessment`, guard new inclusions by source and preserve existing restoration bounds. Reassess both point and bulk actions in `SampleCorrectionCoordinator` under the current generation. A changed decision must return a stale review without writing. Compare evidence, never wall-clock read times.
- In `LocationIngestor.performTodayCapture`, a held visit alone cannot prevent requesting a fix. Check eligible GPS observations for this installation. Keep the existing read-failure and authorization guards.

#### Refresh totals when a fix changes an earlier day

A late same-region fix can remove yesterday's only visit or restore a region. In the `WhereServices` post-persist closure and `DayJournal`, treat each committed location fix as potentially affecting earlier visits, including retries. Invalidate the scan before reading it. For those fixes, bypass `ReminderReconciler`'s covered-today shortcut and rebuild the widget from effective history. Compare the result with the last successfully published snapshot to skip an identical ingest update. Keep forced publication for recovery and generation changes.

Check remote imports, resets and device removal through `DerivedDataReconciler`. Keep daily summaries and issue notifications on their current schedules. Verify they use effective history at their next rebuild. Only the widget and reminder badge require immediate refresh on the live fix path.

#### Prevent a held visit from triggering a welcome

Check eligibility before admitting a committed ongoing visit. Preserve the clearing effect of ended or unknown visit events. Before a new fix can confirm a previously admitted visit, invalidate any visit support the new evidence disqualifies. Extend `RegionArrivals.reconcileEvidence` to check captured support against held visits in its generation-pinned read.

Match saved `RegionStopSupport` by identity and time against held visit rows. An uncommitted foreground fix can legitimately be absent from the store. Check `resolveWelcome` before that fix can confirm an earlier visit. Revalidate saved cards on reactivation and invalidate old support after a drain without a live sample. Recheck recording authority, cancellation and observation revision after suspensions.

Keep independent live fixes eligible. Never replay a released historical visit as a new card or notification. A notification already delivered before detection cannot be recalled by changing the projection.

#### Finish the integration

Update `WhereCore/README.md` for the history, reporting and review contracts. Check ownership again after tracing a late fix from storage to the displayed day. Keep one source of flight decisions.

## Acceptance and verification

Use [running-tests](../../.agents/skills/running-tests/SKILL.md) from the repository root. Add focused cases in the named suites using synthetic observations, a fixed clock, in-memory store, scripted location source and existing spies.

| Requirements | Verification | Expected outcome |
| --- | --- | --- |
| R-04, R-05 | `./test --only WhereCoreTests/LocationHistoryReaderTests --only WhereCoreTests/ReportReaderTests --only WhereCoreTests/WidgetDataReaderTests` | Exercise the table with delivery in both orders, a hold exceeding 24 hours over New Year and another device. Day map, year, Elsewhere and widget agree. Removal, relaunch and revised evidence recompute. A visit-only day disappears while held. |
| R-03, R-04, R-05 | `./test --only WhereCoreTests/FlightPointCorrectionAssessmentTests --only WhereCoreTests/SampleCorrectionCoordinatorTests --only WhereCoreTests/DataIssueScannerTests` | No edit, restoration-only review or flight issue from a hold. A newly unlogged day follows normal missing-day rules. Real revisions survive release. Conflict, manual-day and stale-Apply protections hold. A changed flight cannot cause an unreviewed write. |
| R-05, R-06 | `./test --only WhereCoreTests/WhereServicesTests --only WhereCoreTests/WidgetSnapshotPublisherTests --only WhereCoreTests/ReminderReconcilerTests --only WhereCoreTests/LocationIngestorTests --only WhereCoreTests/RegionArrivalsTests` | A same-region confirming fix refreshes earlier totals and badge. In the full Core run check the next summary and issue notification against that report. Duplicate snapshots avoid redundant reloads. Held visits cannot satisfy capture or trigger welcomes. A delayed release creates no historical welcome. Exercise foreground confirmation, saved-card activation and retry-only drain after a visit becomes held. |
| X-01–X-03 | Round-trip a mixed synthetic history with the existing backup harness. Compare stored samples and revisions before and after holding and release. Run `./test WhereCoreTests`, `./test --architecture-only`, `./swiftformat --lint` and `./test`. | Raw records round-trip exactly. No schema, consent, acquisition-mode or threshold change. Existing test and architecture guards pass. |

Before step 1 and after each step, compare identical synthetic one-year and multi-year histories, including dense callbacks. Record row counts and repeated warm and cold durations using existing [spans](../../Apple/Apps/Where/Guidance/logging.md). Check day locations (500 ms), year report (1 s), issue reads (2 s) and scan (3 s). Count sample fetches and analyzer passes per read. Investigate regressions before landing. If full history exceeds budgets, narrow the evidence query only with demonstrated parity across long gaps and year boundaries. Revisit the plan before introducing a cache or new coordination.

Recheck [remote device removal](../../Specifications/Where/RemoteDeviceRemoval/README.md) because history filtering changes. `VisibleOldSamples` must still correspond to the cutoff-filtered input before any inference. Run `./tla-check RemoteDeviceRemoval`. Expect both current configurations to pass and the broken and two reachability controls to produce their [specified violations](../../Specifications/Where/RemoteDeviceRemoval/manifest.json). In a reader test, a confirming fix exactly at removal cannot release a pre-cutoff visit. Repeat with the tombstone delivered last.

The eligibility calculation is deterministic. Keep the existing post-commit order and joined ingestor work. Verify the [post-write](../../Specifications/Where/PostWriteReconcile/README.md) and [quiescence](../../Specifications/Where/IngestorQuiesce/README.md) mappings with `./tla-check PostWriteReconcile` and `./tla-check IngestorQuiesce`, with the current configurations passing and broken controls violating `BrokenNoEarlyPing` and `NoPersistAfterQuiesceDone` respectively. Those models do not establish visit eligibility. Test reset during a suspended eligibility read and rejection of late observations directly. Revisit [protocol verification](../../.agents/skills/tla-verify-protocol/SKILL.md) if coordination changes.

## Recovery

Propagate failed history reads through existing reader error paths. Never guess that a visit is safe or persist a fallback. Preserve capture's skip-on-error and invalidate unverifiable live support. Retry on the next normal refresh. For an interrupted implementation keep the last verified commit and resume with the failing suite. If surfaces disagree, compare cutoff, source and evidence ranges first. Stop before publishing a partial activation. Rolling back the derived rule needs no record migration. Previously applied user corrections remain in force.

## User stories and requirements

[US-01 and US-02](README.md#user-stories) map to [R-03–R-06](README.md#requirements) through the table, projection, review and refresh checks. [X-01–X-03](README.md#not-required-and-explicitly-avoided) apply.

## Decisions and revisions

The user chose reversible suppression and release from the first supported ground observation on 2026-12-25 ([Q-04 and Q-05](README.md#questions-and-resolutions)). This replaces the initial assumption that all visits would continue to contribute to presence. Permanent deletion cannot recover from a mistaken assessment.

## Progress

- [ ] Verify the shared read and assessment path.
- [ ] Activate the hold and verify projections, corrections, live consumers and budgets.
- [ ] Reassess and verify the shared read before 02a.

## Execution record

Not started.

## Resume point

Wait for an implementation request and completion of 01. Verify the fix-only flight result, then begin step 1.

## Outcome

Not started.
