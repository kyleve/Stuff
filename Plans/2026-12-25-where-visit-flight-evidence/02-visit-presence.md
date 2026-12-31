# 02 — Sync detected flights and hold visits until fixes confirm a stop

- Status: ready
- Depends on: [01 — Use location fixes for flight and border speeds](01-flight-evidence.md)
- Shared context: [Overview](README.md)

## Summary

An iOS visit gives an approximate stop time, which can fall mid-flight.

1. **[Keep in-flight visits out of totals and edits.](#which-visits-count)** Preserve the originals in case later fixes change the result.
2. **[Count eligible visits during taxiing.](#ownership-across-dates)** Once fixes confirm a stop, count from the first ground fix.
3. **[Sync pending and completed flights.](#when-a-flight-syncs-before-its-fixes)** Each device checks the recording phone’s fixes before using a flight.
4. **[Reuse verified flights for day views.](#why-keep-a-checkpoint-on-this-device)** Updates start with [24 hours of GPS history](#how-far-back-to-read) and reach further back for unresolved flights, late fixes or unchecked history.
5. **[Correct past days automatically.](#refresh-totals-when-a-fix-changes-an-earlier-day)** New evidence refreshes the calendar, badge and widget.

## Which visits count?

In this illustrative example Where later identifies minute 15 as the start of the flight. Initially some fixes have yet to sync, so visits may be visible before Where detects the trip. Its first ground fix is at 130 and the stop is confirmed at 140. Read down a column to see one snapshot. Read across to see how the same visit changes.

| Visit time | Before flight detection | Flight pending at 139 | Stop confirmed at 140 |
| --- | --- | --- | --- |
| 14, before departure | Counts | Counts | Counts |
| 15 or 80, during travel | Counts | Held | Held |
| 130, first ground fix | Counts | Held | **Counts** |
| 131, while taxiing | Counts | Held | **Counts** |

Counts means ordinary attribution rules apply, including prior corrections. Minute 80 stays out of totals and Resolve for as long as the flight evidence stands. A visit delivered tomorrow produces the same result as one already on disk. If revised evidence removes the flight, even the minute 80 visit returns to ordinary attribution. If it moves the first ground fix later, the hold expands again.

## Review focus

- [When a flight syncs before its fixes](#when-a-flight-syncs-before-its-fixes) Can a stale completion release a visit or authorize an edit on another device?
- [How far back to read](#how-far-back-to-read) What proves that an empty result means there was no flight, especially after a long gap?
- [Performance and parity](#performance-and-parity) Does the faster query preserve the evidence and the earlier day's answer when a late fix changes the flight?

## What syncs

Today [WhereStore](../../Apple/Apps/Where/WhereCore/Sources/Persistence/WhereStore.swift) can fetch observations. The scanner computes flights anew on a cache miss. Add one queryable SwiftData model, `SDDetectedFlight`, to the same schema and CloudKit configuration as `SDLocationSample`. It also works in the existing offline and in-memory configurations. The table is a rebuildable result of [01](01-flight-evidence.md). Two phones recording the same trip still produce separate tracks.

| Stored fact | Purpose |
| --- | --- |
| Data generation, `recordingDeviceID` and departure sample ID | One logical flight, using [FlightAssessment.ID](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightAssessment.swift). The recorder is the installation that captured the fixes. Resolve its current name from profiles, including renamed or removed devices. |
| Start, last observation, last flight evidence, peak speed and supported intervals with their kinds | Retain the route's travel evidence. Calendar days remain a read-time decision in the current time zone. |
| Pending or completed state, including timing evidence | Query open flights by recorder. Query historical flights by interval and point identity. |
| Ground and airborne IDs, inferred endpoint reasons, evidence extent and detector version | Recover the same assessment, including support before departure. Load original coordinates and current attribution by identity. A correction changes attribution independently of detection. |

Preserve [the progress enum](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightAssessment.swift#L80-L92). Persist the evidence needed to reconstruct it at one supplied time. Use a typed pending outcome carrying an optional live deadline, or completed with `Arrival`. For pending, only a still-cruising observation earns a deadline. Derive it from `lastFlightAt` and the existing freshness policy even if the first read is late.

| At the evaluation time | Progress | Visit rule |
| --- | --- | --- |
| Pending with an unexpired deadline | `flightLikely` | Hold |
| Pending without a deadline or at or past it | `awaitingArrival` | Still hold |
| Stop confirmed, including `uncertainTiming` | `completed(arrival:)` | Release from `firstGroundAt`, retaining `confirmedAt` |

Silence changes presentation without a database write. An uncertain arrival has a confirmed stop. Changed evidence can reopen, split, merge or erase a detection. Keep counts, regions, device names, point decisions and the live banner out of the row. Only this installation's flight can supply its live banner.

## When a flight syncs before its fixes

Each synced row is a candidate until this device checks its own copy of the fixes. Sync shares the result and its recorder across devices. Once verified, the tablet can query the same row by date or device without writing a second copy or reconstructing the trip on each read. The first verification still costs work.

Follow the same trip as above. The tablet already has the phone's visit at 131. Read down as the rest of the history arrives.

| What reaches the tablet | What it can show |
| --- | --- |
| Only the phone's completed flight, no fixes yet | Store the row. No flight to open. The visit counts under ordinary rules. |
| The phone's fixes through 139 | Show a pending flight and hold the visit. Keep the synced completion for later verification. |
| The confirming fix at 140 arrives | Show the completed flight once and count the visit at 131. The recording device is still the phone. |
| An older pending row arrives last | The confirmed stop stands. Do not republish a competing result just because a row arrived. |
| A late contradictory fix invalidates the stop | Reassess the affected track. If arrival is pending again, hold 131 again and invalidate the old edit preview. |

In the reverse order, the fix can establish the stop before a row arrives. If the receiving device has no supporting fixes at all, a flight row alone supplies no presence, suppression, review, edit authority or welcome. [GPS history after removal cutoffs](../../Apple/Apps/Where/WhereCore/Sources/Devices/RecordingDeviceRemovalFilter.swift) determines the answer at each snapshot. Reuse a verified row or compute that answer directly. Never infer arrival or select a winner by sync order, write time or which state looks furthest along.

## Why keep a checkpoint on this device?

Suppose a phone saves the confirming fix at minute 140 and the app closes before updating the flight. On relaunch, the pending row looks valid. A missing row is equally ambiguous. A month with no flights and a month that has never been checked both leave an empty table.

Save one marker in existing preferences for the last store history this installation checked. It lets Where find changes since then, even when a new fix has an old timestamp. In a [synthetic reopen test](README.md#why-the-save-order-matters), a fix saved two days late fell outside the usual window. Reading changes in save order found it.

Syncing that marker would let the phone vouch for data the tablet may never have received. The flights themselves sync. Losing the marker costs a recheck and loses no data.

This is ordinary recovery, including on a new installation after a clean import. A one-time data conversion cannot prevent a later interrupted update. There is no extra migration, user action or local-only table.

## Ownership across dates

Derive the hold from ordered fix-only assessments per recording device. Start inclusively at `startedAt`. A completed flight ends the hold exclusively at `arrival.firstGroundAt`. Only confirmation unlocks that boundary. Pending holds run through the evaluation time. Use the most recent start at or before each visit. The next start on that track ends the previous flight's responsibility for new visits, even when the older one never got an arrival.

No age limit, midnight, silence or app restart releases a visit. An unresolved flight can hold visits for days. This does not extend flight indicators, add supported intervals or make gaps correctable. Other devices, manual assertions and evidence retain their own rules. [Plan 03](03-airborne-presence.md) handles airborne fixes by identity. Until detection, visits may count provisionally.

For example, a Sunday departure with no confirmed arrival can hold a Monday visit. If the same device detects a new flight on Tuesday and confirms a stop at noon, a Tuesday afternoon visit can count. The Monday visit stays held unless evidence changes.

A day query can miss yesterday's flight. Query the preceding flight on each relevant track as well as starts within the requested interval. For the review, also include overlapping observation, travel and restoration bounds and the owner of each affected point ID, even outside the interval. A predecessor used only to decide a hold cannot create a flight indicator. Keep all times absolute until day bucketing.

## How far back to read

A read with verified results only needs the requested samples and matching flights. Apply the 24-hour rule to **updating the flight table**. Leave the scanner's separate neighboring-day context intact. The [19-hour sparse example](README.md#why-start-with-24-hours) motivates the initial size. Neither 24 nor 72 hours caps a flight.

1. For each recorder, start with the previous 24 hours ending at the evaluation instant. Include the entire unchecked span since the last verified pass, even across a week away. For a late change use the earliest affected old or new time and include the 24 hours leading into that change. Use the original source when a different installation makes the update.
2. Extend through the start and supporting fixes of every flight crossing that boundary and the last unresolved flight still governing the interval. Inspect the predecessor even when no new flight was found. A departure can need an earlier ground episode or a corroborating fix before `startedAt`. An old pending flight superseded by a later start need not widen every future read. Revisit it if that start moves or disappears.
3. Prove that the new analysis can join the unchanged prefix. Start at a known independent anchor. For example, during a long stay, find a fix separated from its predecessor by at least the minimum anchor interval. Include enough unchanged ground observations before the changed span to establish a full ground episode and exhaust any crossing displacement or transition window. Keep dense callbacks that can veto a stop. Check [the analyzer](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightTrajectoryAnalyzer.swift) for an open cruise run, grouped segments, prior ground or pending arrival that can affect either side. Only replace assessments whose full dependencies are present. A gap or two matching results alone cannot certify a cut. Widen again if a dependency reaches the edge. Replay that recorder from its beginning if independence cannot be established.
4. Continue through the evaluation instant, including a fix exactly at that time. Reconcile the whole affected set, including neighboring flights and old IDs that disappeared. Recheck previously future-dated fixes when the clock reaches them. For an earlier as-of request, replay through that cutoff without replacing newer results. Never use tomorrow's confirmation in yesterday's as-of snapshot.

Consider a trip with a four-day gap. A fixed window would miss the flight when its confirming fixes arrive.

| Recording history | Where to resume |
| --- | --- |
| Sunday, last fix in flight | Keep the unresolved departure and its preceding support. |
| Monday through Wednesday, visits only | The 24-hour window contains no helpful fixes. The Sunday flight still holds those visits. |
| Thursday, first ground fix and confirmation | Extend back through Sunday's evidence. Confirm a stop on Thursday with uncertain timing. Leave Monday through Wednesday held. |

Replaying only from the stored departure can also lose a flight. The sparse flight starting at minute 5 in `FlightTrajectoryFixtures.sparseFlight()` disappears if the minute 0 fix is clipped.

## Keeping edits reversible

[Day aggregation](../../Apple/Apps/Where/WhereCore/Sources/Days/DayAggregator.swift) counts an empty region set as a logged transit day. [Flight point review](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/FlightPointCorrectionAssessment.swift) interprets it as a possible Restore GPS action. Omit held visits from effective entries altogether. Keep the raw observations, winning revisions and conflicts available separately. Never create an exclusion revision to implement a hold.

A day with only held visits remains unlogged. A separately reviewed transit day still counts. A held point offers no action. When released it follows existing corrections, including reset tombstones. Keep day-level and explicit reset paths intact. A visit cannot be newly included as an in-flight point, even at the inclusive end used for manual fix actions. Preserve restoration of actual earlier exclusions where the existing review permits it and the visit is visible.

## Steps

Use [WhereCore](../../Apple/Apps/Where/WhereCore) paths below. Follow the [device](../../Apple/Apps/Where/WhereCore/Sources/Devices/AGENTS.md), [preference](../../Apple/Apps/Where/WhereCore/Sources/Preferences/AGENTS.md), [location](../../Apple/Apps/Where/WhereCore/Sources/Location/AGENTS.md), [resolution](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/AGENTS.md), [flight](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/AGENTS.md), [day](../../Apple/Apps/Where/WhereCore/Sources/Days/AGENTS.md) and [test](../../Apple/Apps/Where/WhereCore/Tests/AGENTS.md) contracts. Keep each commit green.

### 1. Establish the reference and the synced store

Keep the [fix-only analyzer](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightTrajectoryAnalyzer.swift) as the single inference implementation. Give it removal-filtered tracks through the supplied clock. Preserve normal handling of corrupt observations. Keep `.legacy` separate in direct analyzer inputs. Persisted GPS still requires a recorder. Add a pure decision beside `FlightAssessment` to apply the visit table to ordered assessments. Verify it first with full replay and keep that path for recovery and comparison.

Resolve duplicate identities before choosing anchors. Two different fixes can tie on [time, accuracy and ID](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightTrajectoryAnalyzer.swift#L95-L116). Picking the first could make only one replica detect a flight. Coalesce identical fixes for inference. Check all visible occurrences of each fix ID through the evaluation time, even outside the fetched range or on another recorder. Recheck affected occurrences when a conflict appears or clears. Visits never participate in this fix-only comparison.

Retain divergent copies as possible vetoes. Neither copy can supply positive support, a departure key or an edit target. [Adjacent comparisons](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightGroundInference.swift#L109-L114) can let one copy hide a contradiction from another. Keep the ordinary unambiguous neighbors adjacent. Check every disputed alternative against those neighbors and reject the stop if any one contradicts it. Preserve raw copies and apply the broader edit conflict check separately.

Add typed reads and mutations to `WhereStore` and its implementations. In [SwiftDataStore](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) register the model through `inspectorModelTypes`, use generation-scoped fetches and provide interval, predecessor, pending and point lookup. Keep filter columns queryable, model fields optional as required by this store and the domain value strict. Validate state, ordering, source, version and evidence on decode. A partial, malformed or unsupported result is a miss. Never silently manufacture an empty flight. Fetch evidence for the selected recorder and time range without loading every observation to filter it in Swift.

Treat the flight key as logical. CloudKit can supply physical duplicates. Collapse identical values and accept a conflicting candidate only if it matches the assessment verified for this snapshot. Distinguish the installation computing a row from the recording device. Use a separate publisher ID for repair ownership.

Reuse an existing equal result. Otherwise update this publisher's copy or insert one if absent. Retire this publisher's obsolete copies even when a peer supplies the matching result, including retraction to zero. A partial import must never delete another publisher's work. On explicit year clear, invalidate intersecting evidence, including support outside travel dates, and purge affected results. Include rows in generation cleanup. A late old-generation row stays inert.

Keep flight records and processing progress out of `BackupArchive`. Verify the unmodified format 12 round trip here. Rebuild from the merged history or replacement generation after import, preserving removal cutoffs. Check [02a](02a-ground-decisions.md#2-keep-the-new-choice-readable) for the release gate. This step is groundwork with no change to visible totals.

### 2. Verify and maintain the table

Introduce one WhereCore owner, `FlightHistory`, shared by [LocationHistoryReader](../../Apple/Apps/Where/WhereCore/Sources/Devices/LocationHistoryReader.swift) and maintenance for the open store. Inject it from `WhereServices`, including live, demo, test, widget-data and shared-intent paths. Keep store transactions in the store and inference pure. Readers use the same assessment selection for verified rows and replay.

**Remember covered history.** Keep [one marker](#why-keep-a-checkpoint-on-this-device) in [WherePreferences](../../Apple/Apps/Where/WhereCore/Sources/Preferences/WherePreferences.swift). Bind it to the admitted store, data generation and detector version. Include the verified history transaction's `storeIdentifier`, transaction ID and token, and the evaluation instant through which all tracks have been checked, including spans without flights. Reset clears it. Isolate demo. Discard the marker if its transaction is missing, unreadable, expired or mismatched. Without a verified baseline, replay once.

**Handle stale copies after restart.** Suppose a retired phone left a pending row and another device has since confirmed arrival. Remember only the local persistent IDs of rejected flight rows as exceptions in the same marker. There are normally none. Recheck them when the rows or supporting inputs change. Drop vanished IDs. Filter before choosing a predecessor or applying a fetch limit. A rejected row can also be the only copy of a withdrawn flight. Never depend on the retired phone coming back.

Advance the marker and its exceptions together only when a successful snapshot proves the remaining stored results match replay, including absence. Reuse the proven prefix and check the changed part. Keep flight contents, coordinates and user choices out of the marker.

**Check before reuse.** In `readSnapshot` inspect all transactions since the marker, including commits preceding notification. Separate GPS changes, device removal and flight-only imports. An ID can survive a coordinate or timestamp update. Cover both old and new ranges. If the old value or affected recorder cannot be recovered, widen to the track or whole generation. Rebuild on policy change. A maximum timestamp or a row count cannot establish completeness.

**Read without writing.** If coverage or a row fails verification, supply replayed results in the same snapshot. A missing result, for example after a failed save or a peer deletion, prevents marker advancement. Reuse that replay in memory for this opening only after a successful standalone snapshot. Bind it to the same store, generation, detector, history head and eligible fixes. Recompute live status at the requested time. Drop it at retirement or on a mismatch.

Never repair from a read, guarded Apply or `changes()` subscriber. Never open `perform` inside a standalone snapshot. A guarded write may read its own pending data, which cannot be cached or published as committed evidence.

**Publish only changed results.** Run maintenance at startup or resume and after committed input changes, including journal batches, retry drains, imports, removals and remote history. Serialize per store, coalesce outstanding work and join at teardown. Recheck inputs in `perform(expectedDataGenerationID:)` with a nested `readSnapshot`. Protect against same-generation changes as well as reset. Discard conflicting work and retry from fresh history. Skip or abort unchanged writes before save, since even an empty successful `perform` pings observers.

A flight-only import revalidates reads without triggering reciprocal publication. After a save, check the results and intervening transactions in a fresh snapshot before advancing the marker. Never take the latest token on faith. A fix could have committed in the meantime. Keep failed maintenance retryable without re-enqueuing already committed GPS.

Pass the [performance and parity checks](#performance-and-parity) before switching readers or activating presence. Keep this commit behavior-preserving.

### 3. Share the verified assessment

Replace the analyzer call inside `SampleCorrectionAssessment.assess`. Pass one value containing projected history and relevant flights through `ReportReader` and `DataIssueReads`. Bind the injected clock from `WhereServices`, widget `asOf`, scanner time or coordinator read time once per operation. Update test builders to exercise the same assessment path.

Keep the raw `samples(in:)` contract. Carry only matching revisions and attribution for the requested interval and extra review evidence. Preserve the [store's generation-wide validation](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1442-L1474) before filtering. An inconsistent copy of a revision can point outside the requested day.

Check [cached scans](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/DataIssueScanner.swift) against their source snapshot's generation and history head before reuse. A commit can precede its notification. Preserve invalidation during a scan. Expire at the live deadline, the next fix or visit eligibility change, or a clock rollback. Compare scanner results before applying the hold. Explain changes due to newly visible cross-year evidence.

#### When the other endpoint lies outside the scan

`GPSCorrectionReview.endpointRegions` uses effective attribution at departure and on the ground. For relevant flights, collect the departure and ground IDs before clipping. Resolve their rows, conflicts and revisions in the same snapshot, including matches beyond the normal padding. Keep extra rows separate from day buckets, edits and totals. Bind only the relevant flights' endpoint evidence into `SampleCorrectionProposal.Evidence` so a correction to a distant endpoint that changes the displayed review invalidates both bulk and single-point Apply. Test a cross-year trip with an endpoint beyond 24 hours, verify the label and change its attribution before Apply. Both paths must return stale without writing.

### 4. Apply the hold and refresh its consumers together

- In `Devices/LocationHistoryProjection`, preserve all in-range rows after device cutoffs and their revisions for raw evidence and equality. Expose effective `samples` without held visits. Retain the distinction through context slicing in `SampleCorrectionAssessment`. Compute conflicting identities before withholding, including a visit sharing an ID with a fix. Never suppress a fix by ID alone. Use effective entries for day aggregation, locations, Elsewhere, review points, contributions and edits. Keep the raw backup unchanged.
- In `FlightPointCorrectionAssessment`, guard new inclusions by source and preserve existing restoration bounds. Reassess both point and bulk actions in `SampleCorrectionCoordinator` under the current generation. A changed decision must return a stale review without writing. Compare evidence, never wall-clock read times.
- In `LocationIngestor.performTodayCapture`, a held visit alone cannot prevent requesting a fix. Check eligible GPS observations for this installation. Keep the existing read-failure and authorization guards.

#### Refresh totals when a fix changes an earlier day

A same-region fix can remove yesterday's only visit or restore a region. In [LocationIngestor](../../Apple/Apps/Where/WhereCore/Sources/Location/LocationIngestor.swift#L714-L773), retain committed work and its generation even if rewriting the retry queue fails. An empty retry cannot recover the changed dates. Report the error and reconcile the successful commits under the usual recording and generation guards. Carry whether any committed sample was a fix, including a retry drain followed by a live visit.

In `WhereServices` and `DayJournal` invalidate the scan before recounting. For a fix, bypass `ReminderReconciler`'s covered-today shortcut and rebuild the widget from effective history.

Serialize publications within each of `ReminderReconciler` and `WidgetSnapshotPublisher`, including forced refreshes. After a queued change rebuild from current evidence. Compare to the last successful snapshot only after earlier writes finish. If totals go A → B → A while B is being written, A must win for the badge, reminder schedule and widget. Keep forced publication for recovery and generation changes.

Route remote imports, restore and device removal through `DerivedDataReconciler`. Revalidate saved arrival support after local journal fixes and single or bulk day resets. Local writes get no remote callback. Refresh the widget and badge after local tracking changes as well. Keep daily summaries and issue notifications on their current schedules. Verify they use the same totals at their next rebuild.

Refresh a mounted [day editor](../../Apple/Apps/Where/WhereUI/Sources/Elsewhere/DayRelabelView.swift#L105-L120) when that day's evidence changes. A task keyed only to the date leaves old points on the map. Discard late responses while preserving the draft.

#### Refresh when time changes which observations count

A confirming fix dated one minute ahead can change yesterday's report without a new save. A future visit can also enter a pending hold when its time arrives. [YearReportModel](../../Apple/Apps/Where/WhereUI/Sources/Model/YearReportModel.swift#L699-L722) currently refreshes just the scan at a presentation deadline. Return the next relevant change in eligibility separately from live status expiry. In the foreground, schedule the earlier event. Keep a status-only change cheap.

Reassess the affected track for a newly eligible fix. For a visit, check the existing hold without running detection. Refresh the mounted report, map and scan, revalidate welcome support and rebuild the badge and widget. Bypass [same-day widget reuse](../../Apple/Apps/Where/WhereCore/Sources/Widgets/WidgetSnapshotPublisher.swift#L42-L64). Catch up on activation and when a deadline passed during a suspended read, even if the flight row needs no update. Cancel on deactivation. No background polling.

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
| R-11, R-12 | `./test --only WhereCoreTests/SwiftDataStoreTests --only WhereCoreTests/StoreRemoteChangeSourceTests --only WhereCoreTests/WherePreferencesTests --only WhereCoreTests/BackupCoordinatorTests` | Exercise independent stores, rename, removal, year clear, reset, Merge twice and Replace. Verify the correct generation, recorder and current display name. Only the proposed table changes the schema. Raw observations and revisions still round-trip through format 12 without derived results. |
| X-01–X-04 | `./test WhereCoreTests`, `./test --architecture-only`, `./swiftformat --lint` and `./test` | No consent, acquisition, inference threshold or archive format change in 02. Existing authority and architecture guards pass. |

Run [both delivery orders](#when-a-flight-syncs-before-its-fixes) with two writer identities. Include an offline return, stale completion, duplicates, conflicting versions, missing and malformed rows, an import before notification and withdrawal of the final flight. Verify one logical result per recorder and departure, matching full replay, no writes on repeated reads and no publication loop.

Before shared rollout repeat on two controlled devices with real CloudKit mirroring. Include the [fixture with 10,000 cruise fixes](../../Apple/Apps/Where/WhereCore/Tests/FlightPointCorrectionAssessmentTests.swift#L175-L184) on disk and across devices. Verify the full set of IDs and intervals survives. Record that separately from local simulation.

Extend the [retry cleanup failure test](../../Apple/Apps/Where/WhereCore/Tests/LocationIngestorTests.swift#L605-L625) with a late confirming fix. Verify the welcome, badge and widget without another sample. Repeat with a following live visit. Suspend widget and reminder publication independently at B, retract to A and verify the final file and badge. Exercise local resets, a changed tracking choice and the mounted map with an unsaved draft.

Run `./test --only WhereUITests/YearReportModelTests` and the Core consumer suites above. Advance the clock across a future confirmation without another save, in the foreground, while suspended and across reactivation. Repeat with just a future visit during a pending flight. Verify every affected surface refreshes even when no flight row changes. Crossing only a live deadline must leave totals unchanged.

### Performance and parity

Before switching readers run `./test --only WhereCoreTests/FlightTrajectoryAnalyzerTests --only WhereCoreTests/FlightDisplacementInferenceTests --only WhereCoreTests/FlightGroundInferenceTests`. Add a comparison against full replay at each input prefix and after late insertion, reordering, deletion and same-ID mutation. Check dates, progress and deadline, exact memberships, intervals, endpoint reasons, labels and proposals through the appropriate reader suites. Cover the following cases.

- The [19-hour example](README.md#why-start-with-24-hours), four days of silence, dense callbacks spanning the cut, unsupported gaps and an earlier pending trip overtaken by a later start.
- A split, merge, changed departure ID, reopened arrival and retraction to zero. Compare both sides of a year boundary and two recorders with identical times.
- A crash after saving a fix but before saving flights, history with no flights, a replaced store, expired history, clock rollback, live deadline equality and a future fix becoming eligible without another save.
- Three fixes at minutes 0, 5 and 10 at 0, 75 and 150 km east. Add a conflicting copy of the middle fix at 0 km with the same ID, timestamp and accuracy. Reverse delivery. Both replicas must withhold the disputed cruise and agree about a minute 1 visit. Remove the conflict and verify recognition. Repeat with distant reuse of a departure ID.
- Stationary anchors at 0, 5 and 10 minutes. Add two copies of one fix at second 1, at 25 and 40 m east. Give all fixes 10 m accuracy. The 40 m copy vetoes this stop in either order.
- A retired publisher whose pending row coexists with a completion or survives withdrawal. Reopen twice, then append. Require correct predecessor and membership queries without another full replay. Replacing a rejected row and changing the inputs must both trigger reconsideration.
- Delete the only matching row, then fail a repair. Repeating a day read against unchanged evidence must reuse its verified answer until normal maintenance repairs the table. Never advance the marker for that gap. Exclude uncommitted changes from reuse.
- Import two physical rows with the same revision ID targeting different samples, one outside the selected day. The read must still reject the conflict. Check an incomplete revision as well.

Compare the same synthetic one-year history and [five-year baseline](README.md#why-start-with-24-hours) before step 1, after step 2 and at activation. Record fetched intervals, sample, flight and revision counts, inference passes, writes and repeated warm and cold durations with [Where spans](../../Apple/Apps/Where/Guidance/logging.md). Measure first build, ordinary append, late import and relaunch separately.

A verified day read should do no replay. A typical append with a proven boundary should avoid the earlier years. Check day locations (500 ms), year report (1 s), issue reads (2 s), scan (3 s) and post-persist work (2 s). Resolve regressions before activation. Keep existing revision checks intact if optimizing those reads.

### Ordering checks

Follow [protocol verification](../../.agents/skills/tla-verify-protocol/SKILL.md). Create a PlusCal model in `Specifications/Where/FlightHistory` before enabling incremental reuse. Model two replicas, one recorder, one and then two evidence changes, a reset, separately delivered rows and fixes, cancellation and a suspended writer. Abstract inference as a deterministic result of visible input, including no flight.

Run `./tla-check FlightHistory`. Require well-typed states, no unintended deadlocks, answers equal to the snapshot's evidence and no marker beyond verified history. Deliberately trusting a remote completion and saving a later, unchecked token must violate the respective safety invariants. Include reachability controls for cancellation, empty history and retraction. Reproduce significant traces with deterministic barriers against real stores.

Recheck [RemoteDeviceRemoval](../../Specifications/Where/RemoteDeviceRemoval/README.md), [StorePerformSerialization](../../Specifications/Where/StorePerformSerialization/README.md) and [IngestorQuiesce](../../Specifications/Where/IngestorQuiesce/README.md) with `./tla-check RemoteDeviceRemoval StorePerformSerialization IngestorQuiesce`. Require the manifest outcomes for passing, broken and reachability cases. Map `VisibleOldSamples` to the cutoff-filtered input. A confirming fix exactly at removal cannot release a pre-cutoff visit. Repeat with the tombstone delivered last. Test reset during suspended work and rejection of a late observation.

[PostWriteReconcile](../../Specifications/Where/PostWriteReconcile/README.md) assumes the change ping follows widget publication. [SwiftDataStore](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L963-L988) pings before [DayJournal](../../Apple/Apps/Where/WhereCore/Sources/Journal/DayJournal.swift#L70-L93) starts reconciliation. Align the model, mapping and controls with that ordering before citing it. Run `./tla-check PostWriteReconcile`. Permit early pings and require the newest badge and widget after overlapping publications settle. Broken controls must leave B visible on each output independently after the return to A. The models check ordering only. The replay tests establish the flight rules.

## Recovery

Keep committed GPS and the last proven checkpoint if flight publication fails. Recompute from evidence on demand and retry maintenance at the next normal opportunity. Propagate history read failures through existing reader paths. Preserve capture's skip-on-error and invalidate unverifiable live support. Never guess that a visit is safe. If surfaces disagree, compare recorder, cutoff, assessment time and evidence range first. Stop rollout and resume with the failing fixture. After release follow [02a recovery](02a-ground-decisions.md#recovery).

## User stories and requirements

[US-01, US-02 and US-04](README.md#user-stories) map to [R-03–R-06, R-11 and R-12](README.md#requirements) through the table, replay, projection, review and refresh checks. [X-01–X-04](README.md#not-required-and-explicitly-avoided) apply.

## Decisions and revisions

The user chose reversible suppression and release from the first supported ground observation on 2026-12-25 ([Q-04 and Q-05](README.md#questions-and-resolutions)). This replaces the initial assumption that all visits would continue to contribute to presence. Permanent deletion cannot recover from a mistaken assessment. [Q-10 through Q-12](README.md#questions-and-resolutions) cover the later sync, lookback and recovery decisions.

## Progress

- [ ] Verify the reference, table and backup boundary.
- [ ] Verify incremental maintenance, ordering and parity before activation.
- [ ] Verify the shared read and assessment path.
- [ ] Activate the hold and verify projections, corrections, live consumers and budgets.
- [ ] Reassess and verify the shared read before 02a.

## Execution record

Not started.

## Resume point

Wait for an implementation request and completion of 01. Confirm fix-only results and record the baseline before step 1.

## Outcome

Not started.
