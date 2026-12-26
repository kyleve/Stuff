# 01 · Daily Presence

- Status: ready
- Depends on: None. Start on `main`.
- [Overview](README.md) · [STU-202](https://linear.app/kve/issue/STU-202)

## Summary

Where can load a year of individual locations to answer a Siri question about one date or refresh the widget.

1. **[Answer Siri from one verified daily record.](#3-activate-readers-and-check-rollout)** Reports and widgets can reuse those records for annual totals.
2. **[Keep transit days distinct from missing days.](#what-counts-as-a-day)** A logged day can count toward several regions or none.
3. **[Reflect corrections on the next read.](#when-is-a-saved-result-safe)** If Where cannot verify a saved result, it recalculates from the records on this device.

## What counts as a day?

A **logged** day has a row. Marking the only recorded point as transit leaves a logged day with no regional credit. It stays off the missing-days list. Deleting that last point, with no manual entry remaining, removes the day and makes it missing. An absent row only tells the reader this when the range has been checked.

[DayAggregator](../../Apple/Apps/Where/WhereCore/Sources/Days/DayAggregator.swift#L222-L254) already unions effective samples and additive entries, then replaces the result with an authoritative day if present. Keep that rule in one place. Save the sorted, distinct result, including Other. Preserve [manual entries](../../Apple/Apps/Where/WhereCore/Sources/Days/DayPresence.swift#L15-L26) with their original audit and author. A calculated day returned to the app has neither.

Two devices can supply conflicting authoritative entries for the same date. [The existing read](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1914-L1949) orders them only by day, and the aggregator uses the last one. Keep disputed dates and dependent visit groups on the original read path while the conflict remains. Never choose a new winner or share an arbitrary result. Identical copies need no new tie-breaker.

### Which day owns a point?

Illustrative example for two readers of the same history. Both track New York and California. The only inputs are a New York point at 00:30 on January 1 in New York and an additive California entry dated January 1.

| Reader’s time zone | December 31 | January 1 |
| --- | --- | --- |
| New York | Unlogged | California and New York |
| Los Angeles | New York | California |

Use the [injected Gregorian calendar](../../Apple/Apps/Where/Guidance/dates.md) for every interval in the operation. A stable `DailyPresenceID` combines the data generation, reporting time zone identifier and `CalendarDay.iso8601`. Derive day bounds from successive local midnights, including short and long days. Use an inclusive day range and half-open instant range. Never turn a manual date into an instant for storage.

The proposed `SDDailyPresence` carries that ID, region IDs, the publishing installation ID, the ordered tracked IDs used for matching and versions for the calendar rules, geometry and presence policy. Use versions to reject stale calculations while preserving links to the same day across recomputation. Record the zone rules version in the verification context. Revalidate after a change. A new zone gets its own results on demand. A phone’s local day must never replace a tablet’s different local day.

## When is a saved result safe?

Imagine a tablet with no Tuesday records. The phone sends a calculated day, the supporting point and then a correction. Each row can arrive separately.

| In arrival order on the tablet | What a fresh Tuesday query should say |
| --- | --- |
| A summary says California. The point is still missing. | Unlogged. The tablet has no supporting observation yet. |
| The California point commits. Its notification is still queued. | California. The store already contains the point. |
| A worker saves a California summary. A correction then excludes the point before the worker records its progress. | Logged transit. Recheck the change before certifying any summary. |

If the worker simply marked the newest transaction as checked, it could claim to have included the correction and keep showing California. **Replay** means calculating the answer directly from the original records available on this device, bypassing derived tables.

Keep one small, disposable verification record in [WherePreferences](../../Apple/Apps/Where/WhereCore/Sources/Preferences/WherePreferences.swift) for each calculation and covered scope. It identifies the admitted physical store and installation, generation, exact policy and calendar context, checked range, and the local SwiftData history token and transaction ID for which the answers matched replay. Record any local persistent IDs of rejected copies in the same value. Bound this metadata by evicting coverage together with its exceptions. Never persist observations, results or an independent list of visits there. A verified year includes the gaps between logged days.

| What the reader knows inside [`readSnapshot`](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L794-L849) | What it can return |
| --- | --- |
| Verified range with no relevant change since the recorded transaction | Query matching rows for the day or year. Collapse identical copies and exclude previously rejected ones. A verified gap is unlogged. |
| Complete intervening history with known affected dates | Reuse untouched days. Recompute affected days through the original reader, replacing their previous sets even when they become empty or disappear. |
| Missing, pruned or ambiguous history, wrong context, broken row, incomplete coverage or pending edits in this transaction | Replay the requested scope from the original records. Never turn a failed source read into zero days. |

Verify the saved transaction still exists in that store. A new or fully pruned store may have no transaction. Replay without minting a placeholder or saving an empty transaction. Inspect changes from every author through the snapshot’s head, including changes to derived rows. A newly arrived, changed or deleted copy needs fresh verification. If it cannot be located safely, discard the affected coverage. Do not trust the latest timestamp, count or an in-memory notification. Preserve the enclosing store’s own failure and conflict checks when history itself cannot be read.

### How far to recompute

For an ordinary inserted point, resolve its persisted value and recompute that local day from **all** its contributors. A second device might still support the same region. Apply the following rules to every verified range that could be affected, including when the app was closed.

| Source change | Work required |
| --- | --- |
| Updated or deleted observation, manual day or point correction | Cover old and new days, all matching occurrences and any earlier year. A revision can precede its point. Widen if old values are unavailable. |
| Removal or earlier cutoff | Apply the [earliest cutoff](../../Apple/Apps/Where/WhereCore/Sources/Devices/RecordingDeviceRemovalFilter.swift) to that recorder’s GPS only. Revisit all intersecting dates. |
| Tracked membership, geometry or policy | Recheck affected scopes. Reordering the display or changing a color alone leaves canonical matches intact. Refresh presentation data separately. |
| Clear, reset, Replace or Merge | Invalidate affected dates across zones, including year boundaries. Discard old-generation proofs. Recheck merged records, surviving cutoffs and reset tombstones. |

Use the evidence to set the repair range. When the affected dates cannot be proven, widen to the relevant ranges, up to the whole active history.

### What must be true before reuse?

**Check the original scope for errors.** [Revision validation](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1442-L1475) checks the entire generation whenever any sample is visible in the original query. Even a January Siri lookup currently considers December points. Validate all revisions when establishing coverage and again after any revision change. If that check fails, decline reuse and run the original query with its original window. This preserves the empty-input shortcut. A manual-only year can still succeed while a year with a visible point must surface the error. The picker’s window ends at the next local midnight after its cutoff.

**Check the actual geometry.** [RegionAttributor](../../Apple/Apps/Where/RegionKit/Sources/RegionAttributor.swift#L143-L196) can skip a missing polygon in Release. A missing earlier polygon could let the wrong region win. Require a valid catalog and complete ordered loaded geometry for the requested loggable regions before certifying a new calculation. Expose that fact at the geometry owner. A known degraded load, unknown policy or injected matcher without verified identity must bypass stored results and publication. Keep the existing direct behavior. A warm visit read does not load catalog polygons just to check a previously verified calculation under the same bundled version.

## Steps

### 1. Share the report calculation

In [ReportReader](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ReportReader.swift) keep a source-only calculation through `LocationHistoryReader.projection` and `DayAggregator` for comparison and recovery. Extract the conversion from final days to sorted `YearReport` and totals. Have [WidgetDataReader](../../Apple/Apps/Where/WhereCore/Sources/Widgets/WidgetDataReader.swift) use the same report selection inside its existing snapshot with current appearances. Preserve callers with injected immutable attributors. Bypass reuse if their policy cannot be identified. Prove equivalent reports before activating storage.

### 2. Add the day table and verify the write protocol

Extend [WhereStore](../../Apple/Apps/Where/WhereCore/Sources/Persistence/WhereStore.swift) with typed range reads, history inspection and guarded mutations. Keep physical SwiftData identities and history decoding behind the adapter. Return opaque verification data with a typed outcome for unchanged, affected ranges or replay required. Update the stores in [LocationIngestorTests](../../Apple/Apps/Where/WhereCore/Tests/LocationIngestorTests.swift), [WhereServicesTests](../../Apple/Apps/Where/WhereCore/Tests/WhereServicesTests.swift) and [TestStore](../../Apple/Apps/Where/WhereUI/Tests/Support/TestStore.swift). Distinguish unsupported verification from an empty result.

Register the model in [`inspectorModelTypes`](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L625-L644). Use queryable generation, zone and day columns, [composite ID encoding](../../Apple/Apps/Where/WhereCore/Sources/Persistence/WhereStoreURLCodable.swift) and strict domain validation of optional storage fields. Treat malformed, unknown or incompatible rows as misses. Include the publisher in the physical copy’s identity, never the logical day ID. Add generation [cleanup](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1273-L1322) and [year clear](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1951-L1989). Purge derived data affected by destructive operations even if the original points have already gone. Rebuild surviving days at zone boundaries.

#### When can the worker run?

[WhereServices](../../Apple/Apps/Where/WhereCore/Sources/WhereServices.swift) owns one proposed `PresenceMaintenance` worker per open store. It serializes and coalesces work. Keep selection and replay in a read-only collaborator used by `ReportReader`. A reader never waits on a worker holding or requesting the store slot. Intents share the same services. Demo uses isolated storage and preferences.

Construction alone is too early. [A scope can still lose access](../../Apple/Apps/Where/WhereUI/Sources/Model/WhereScope.swift#L199-L205). Activate only after [import recovery and session admission](../../Apple/Apps/Where/WhereUI/Sources/Launch/WhereLaunchSteps.swift#L97-L127). Reopening the same store can leave its data generation unchanged. A worker from the previous session still loses its right to publish. Bind each job to the current store opening, installation and compatibility admission, including its epoch. Persist coverage for reuse only in the same physical store and domain. A new opening checks it again.

Revoke the worker’s permission synchronously on [loss of access](../../Apple/Apps/Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift#L45-L80), rejoin or [retirement](../../Apple/Apps/Where/WhereUI/Sources/Model/WhereModel.swift#L826-L868), before suspending for shutdown. Close new work, cancel and join the old task without delaying GPS stop. Pause and drain before reset or import. Resume only on a still-admitted rollback or after successful import under fresh evidence. Never reactivate after committed erasure, even when cleanup fails.

A [queued store waiter](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L748-L775) can resume after cancellation. Recheck ownership and cancellation after acquiring the slot, immediately before the guarded save, and when recording verification. Use the same synchronized permission for revocation and admission of each effect. A save already admitted may finish. Its rows remain unverified if retirement won before the progress update. No late task may advance coverage, enqueue a retry or cancel a replacement.

#### Save order

1. Schedule the current year on activation or resume. Catch up from committed history after source changes, including a [retry save that precedes outbox failure](../../Apple/Apps/Where/WhereCore/Sources/Location/LocationIngestor.swift#L733-L773). Have explicit user requests for an older year or a date enqueue that range through the services outside the read transaction. Observer refreshes and automatic retries never signal a new user request. Never queue pending mutation results.
2. Calculate from one successful source snapshot. Compare the complete intended result with existing candidates. Reuse any verified equivalent copy. Update or retract only this publisher’s stale copies during routine repair. Never union competing summaries, delete a peer’s work on partial evidence or republish on every import. Record rejected copies even for a withdrawn day. Skip unchanged writes.
3. For changes, use `perform(expectedDataGenerationID:)` with nested `readSnapshot`. Recheck the captured inputs and history head before writing. Abort on a race, including a newly unnecessary write. Retry from fresh state. Even a successful empty [`perform`](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L942-L988) signals readers.
4. In a fresh standalone snapshot compare saved rows to the expected results and check every intervening commit. If another edit landed, verify its effects or leave coverage stale. Advance the verification record only after that snapshot succeeds, bound to its exact transaction. A crash after the save leaves a harmless older marker. A later commit will be seen on the next read.

#### Who responds to a save?

Today even a summary arriving from a tablet would wake [the recording controller](../../Apple/Apps/Where/WhereCore/Sources/Devices/DeviceRecordingController.swift#L107-L117) and [all remote reconcilers](../../Apple/Apps/Where/WhereCore/Sources/WhereServices.swift#L353-L358). A picker’s automatic reload could start the same work again.

Keep the store’s all-commit and remote signals. Add a source-only subscription to the same broadcaster. Route `WhereServices.dataChangeUpdates`, live attribution, recording, scanner invalidation and remote output reconciliation through the corresponding source subscriptions. Keep [compatibility observation](../../Apple/Apps/Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift#L147-L162) on the full remote stream. Use the same classification for local and remote work.

- Classify local saves from all inserted, changed and deleted models. Extend [the remote classifier](../../Apple/Apps/Where/WhereCore/Sources/Persistence/StoreRemoteChangeSource.swift#L80-L151) to inspect every external transaction since its cursor. A batch qualifies as maintenance alone only if every change is provably to one of the derived types.
- Filter **before** a pending event can be overwritten, both at the [remote stream](../../Apple/Apps/Where/WhereCore/Sources/Persistence/StoreRemoteChangeSource.swift#L80-L84) and the [store broadcaster](../../Apple/Apps/Where/WhereCore/Sources/Persistence/StoreChangeBroadcaster.swift#L37-L47). A correction followed by a summary must retain its source notification. Mixed, unfamiliar or unreadable changes get ordinary source effects. Preserve existing awaited local side effects. Use durable evidence to decide repairs. If the change cannot be classified, retain the normal refresh and defer publication until a proven source change or explicit demand.
- For maintenance alone, recheck coverage on the next read. Do not schedule a reciprocal write, a heartbeat, a scan or a notification. Missing results can wait for the next explicit request or resume.

#### What if the correction is already being read?

A correction removes the last qualifying Nevada visit and starts a picker refresh. A summary arrives during the read. [The store](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L815-L835) rejects the interrupted snapshot. The new filter correctly sends no second source notification, so the picker could keep listing Nevada until the next unrelated edit. The same sequence can leave [the year view](../../Apple/Apps/Where/WhereUI/Sources/Model/YearReportModel.swift#L740-L769) in an error state, [stop recording](../../Apple/Apps/Where/WhereCore/Sources/Devices/DeviceRecordingController.swift#L586-L636) or [publish an empty widget](../../Apple/Apps/Where/WhereCore/Sources/Widgets/WidgetSnapshotPublisher.swift#L66-L98).

Keep rejecting the interrupted snapshot. When the generation is unchanged and **every** intervening transaction is proven to be maintenance alone, distinguish that interruption from an actual generation change. Offer one immediate retry from a fresh snapshot under the same admission, only for explicitly repeatable, standalone reads. Use it for [recording policy](../../Apple/Apps/Where/WhereCore/Sources/Devices/RecordingDevicePolicyResolver.swift#L17-L39), reports, scanner inputs, picker history, reminders and widget data. Retry the read before applying effects. Never replay a mutation, arbitrary closure or side effect.

If contention repeats, the owner of the interrupted refresh keeps one pending request. Release store and controller slots, coalesce later updates and retry with bounded backoff while still active. A newer request supersedes the old one. Cancellation, dismissal or retirement ends that owner’s retries. A one-shot query may report a transient failure after its retry. An isolated summary starts no refresh. Keep true or uncertain generation changes and unverified recording authority on the existing protective paths. Never publish or mark an empty widget fresh solely because a summary interrupted the read.

#### Check the race before switching readers

Add `Specifications/Where/PresenceVerification` following [the protocol skill](../../.agents/skills/tla-verify-protocol/SKILL.md). Model two publishers, one and two days, a source change, separate row arrival, save failure, restart, reset and retirement between snapshot, save and verification. Include re-admission on the same physical store and generation. Deliver a summary both before a source notification is consumed and during its refresh. A pending refresh must survive rejection until success, supersession or retirement. Require that an admitted answer equals replay at its read boundary and retired work cannot certify a new store. Check types, deadlocks and reachability of missing data, overlapping edits and recovery. Assume no eventual network delivery.

Use `./tla-check --list` and `./tla-check PresenceVerification StorePerformSerialization RemoteDeviceRemoval ScopeExclusivity CompatibilityLockout`. With the same bounds, trusting a peer row or blindly stamping the latest transaction after save must each produce a stale-answer trace. Dropping an earlier source wake or admitting a revoked waiter must also fail the corresponding control. The guarded design must preserve pending source work and reject late publication. Check existing manifest expectations. Match each suspension and transaction to actual code and turn the traces into controlled two-context tests. An inconclusive run blocks activation.

[PostWriteReconcile](../../Specifications/Where/PostWriteReconcile/README.md) assumes notification after widgets. The [store](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L975-L988) can notify before [journal reconciliation](../../Apple/Apps/Where/WhereCore/Sources/Journal/DayJournal.swift#L58-L93). Model that real order here. Do not rely on the older model as evidence of freshness or change public notification ordering.

### 3. Activate readers and check rollout

Use verified days for `yearReport` and add a day-specific `ReportReader` query for [`WhereIntentReader.regions(on:)`](../../Apple/Apps/Where/WhereIntents/Sources/WhereIntentReader.swift#L26-L44). On an unverified date preserve the original year query’s error behavior. Keep the receipt-checked Today shortcut, widget file boundary, reminder, issue and summary schedules. A [detailed report or issue scan](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ReportReader.swift#L52-L142) still needs one consistent evidence snapshot. Never gate map or scan refresh on daily equality.

Apply the [rollout checks](#rollout-checks) before each phase ships. Document the read path, table and limits in [WhereCore](../../Apple/Apps/Where/WhereCore/README.md) and update [Intents](../../Apple/Apps/Where/WhereIntents/README.md) for the date query.

## Acceptance and verification

Run from the repository root. Use [Where testing guidance](../../Apple/Apps/Where/Guidance/testing.md) and [the checks skill](../../.agents/skills/running-tests/SKILL.md).

- **R-01, R-02.** Run `./test --only WhereCoreTests/DayAggregatorTests --only WhereCoreTests/ReportReaderTests --only WhereCoreTests/WidgetDataReaderTests --only WhereIntentsTests/WhereIntentReaderTests`. Compare explicit expected days and forced replay for the example, DST, leap day, transit, missing days, multiple recorders, overrides, reset and empty years. A verified single-date read fetches that day. Start with a manual-only January and a malformed revision. Add the year’s first visible point in July, then hide it by cutoff. The January answer must succeed, fail, then succeed just as the year read does. A verified annual read fetches the day rows and skips observations, manual rows and revision scans.
- **R-05, R-07.** Run `./test --only WhereCoreTests/SwiftDataStoreTests --only WhereCoreTests/StoreRemoteChangeSourceTests --only WhereCoreTests/WhereServicesTests --only WhereCoreTests/WherePreferencesTests`. On disk force a same-generation edit before its notification, token loss, an out-of-order peer, malformed and conflicting copies, interruption after save and a reset during repair. Force an ID to move between years. A late result cannot win. Check one notification per source commit separately from additional changed-only saves. Repeated reads and imports must settle without an echo.
- **R-05, R-07.** Run `./test --only WhereCoreTests/RemoteDataChangeReconcilerTests --only WhereCoreTests/DeviceRecordingControllerTests --only WhereCoreTests/WidgetSnapshotPublisherTests --only WhereCoreTests/ReminderReconcilerTests --only WhereUITests/YearReportModelTests --only WhereUITests/WhereCompatibilityModelTests --only WhereUITests/WhereSessionTests`. Hold a worker behind the store slot, revoke access and request a new session. Verify retirement waits, release the worker and reopen the same generation. Expect no obsolete save, marker or retry. Test failed reset and committed erasure separately. Cross a widget read with a maintenance import. Expect the real totals on retry. Recheck true reset separately. Deliver a maintenance-only import, then a coalesced edit and summary. Only the second triggers normal source effects. Then interrupt a running source refresh twice with maintenance alone. Release contention with no later edit. Require recovery of recording policy, year, reminders and widget without duplicate side effects. Repeat with a real removal, then with shutdown while a retry is pending.
- **R-05.** Reverse two conflicting authoritative rows, repeat with identical copies, then remove the conflict. Only unambiguous answers can be certified. Drop the first overlapping polygon and restore it on reopen without changing versions. The degraded result cannot survive recovery.
- **R-06.** Follow [the paired measurements](README.md#how-to-measure-each-delivery) for Siri, reports, reminder reconciliation and widget publication. Compare a same-day insert against full replay. It must not load unrelated days’ points. Include the cost of validating correction history on a single-day map per STU-202.
- **X-01–03.** Inspect detail, scanner and widget inputs. Move a pin without changing totals. Require the new pin and fresh review evidence. A user request may queue an uncovered range for maintenance. It must leave reminder, issue-alert and summary schedules unchanged and request no permissions.

### Rollout checks

For R-05–07 in **each** phase, run `./test --architecture-only` after wiring changes and `./test WhereCoreTests WhereUITests WhereIntentsTests RegionKitTests`. Include `./test WhereTests` for the host’s Inspector model discovery. Check the compatibility, receipt, backup service and coordinator suites. Run `./test --dry-run` then `./test` for remaining affected coverage.

Exercise synced and local stores, demo isolation, fresh install, app reopen, old and new clients, one offline edit on each device, removal, year clear, Merge, Replace, reset and a late old-generation delivery. Confirm each device against the original records, including author and audit fields. Rebuild after importing a backup with no derived rows. No derived model or verification metadata belongs in [the archive](../../Apple/Apps/Where/WhereCore/Sources/Backup/BackupArchive.swift).

On this base the archive is version 12 and [account semantics](../../Apple/Apps/Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) are version 6. Recheck the execution base. Retain both for purely additive, disposable data only after verifying schema interoperability and old-client writes, including clear and reset. Validate the Development CloudKit schema and promotion requirements before release. If compatibility fails, pause rollout and revise the plan for the required gate and supported restore path. Never lower the version floor or add an in-app migration.

## Recovery

A failed repair cannot undo a source save, duplicate an ingest or bypass a failed read. Log a classified warning, discard unverifiable coverage and serve source replay. Resume from current evidence on the next bounded retry, demand or activation. On retirement cancel and join. For a failed release gate keep the previous reader and stop publishing new derived rows. Preserve originals and the current version floor.

## User stories and requirements

[US-01, US-04](README.md#user-stories) drive [R-01, R-02 and R-05–07](README.md#requirements). This phase establishes day queries, coverage, publication and recovery for later phases. [X-01–03](README.md#not-required-and-explicitly-avoided) apply. No new totals table or change to detection.

## Decisions and revisions

2026-12-25 · [Q-01](README.md#q-01) preserves logical days across repairs. [Q-03](README.md#q-03) and [Q-04](README.md#q-04) separate synced answers from each store’s verification. Implementing the first day reader exercises that mechanism without a separate infrastructure delivery.

## Progress

- [ ] Share aggregation and verify the source path.
- [ ] Add storage and verify publication and recovery.
- [ ] Activate, measure, reassess and publish after review.

## Execution record

Not started. No runtime results for this phase.

## Resume point

Await implementation authorization. Recheck the base and begin with the two-reader date example in step 1.

## Outcome

Pending implementation.
