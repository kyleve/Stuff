# Mr Sync for Where

A traveler changes the destination of a stay on their iPhone. Their offline iPad still shows the old destination when they extend the trip. Both saves succeed. Today, choosing either complete stay can discard a deliberate edit.

WhereCore would declare what each change means. **Mr Sync** (Swift module `MrSync`) would handle how devices save, exchange and combine those changes. A screen should read an ordinary, consistent local result even after months offline.

## What should survive a save?

Illustrative replay with the same starting stay, exact dates and two independent edits. The region and departure are the only fields shown.

| State | Region | Departure |
| --- | --- | --- |
| Both editors open | France | March 10 |
| Phone changes the region | **Spain** | March 10 |
| Tablet extends the trip | France | **March 12** |
| If the tablet’s whole revision wins today | France | **March 12** |
| Required result on both devices | **Spain** | **March 12** |

Keeping both whole revisions preserves evidence, yet neither says which field the person meant to change. Compare the final draft with what the person saw. Record only the intended edits and keep their original authors. Replay the same changes in either order, including on a fresh installation. Both devices agreeing on France would still be a failure.

## Review focus

- [What crosses the boundary?](#what-crosses-the-boundary) Can a developer use a Where value and understand its merge behavior without working with a persistence record?
- [One save, two stays](02-local-contexts.md#one-save-two-stays) Can an observer ever see half a move? What if one piece never arrives?
- [What could disprove this design?](01-replay.md#what-would-rule-it-out) Can a delayed edit or retry destroy a newer change?
- [What is still open?](#questions-and-resolutions) Which decisions need the next discussion before a production design is possible?

## Planning checkpoint

December 18, 2026 · [STU-391](https://linear.app/kve/issue/STU-391) · source [55705daee](https://github.com/kyleve/Stuff/tree/55705daeef3f99daa0ee53739a52822175c750e4). The owner requested a plan and separate roadmap, chose Mr Sync and limited the first version to Where. Planning only. No library, app change, iCloud trial or release requested.

Reviewed the proposed [local experiment](01-replay.md) and three outlines against the merged work and [#738](https://github.com/kyleve/Stuff/pull/738). Next discussion is [transport](03-transport.md). Keep [conflict outcomes](#q-02) and [first sync](#q-04) open. Execution awaits a separate request.

## What crosses the boundary?

WhereCore owns the meaning of a trip, the rules for valid dates and what someone confirmed in a preview. It declares stable identities, field policies and which relationships matter for a result. Mr Sync owns change tracking, deduplication, compatibility checks, storage, replay and observation. The app still chooses the account, store and recording authority through its existing services. Views continue to use [WhereServices](../../Where/WhereCore/Sources/WhereServices.swift).

Illustrative Swift only. The existing [PlannedStay](../../Where/WhereCore/Sources/Forecasting/PlannedStay.swift) has validated, immutable values. The sketch omits the initializer, validation, nested types and stable field identifiers. Whether macros, property wrappers or a combination generate the declarations is open.

```swift
@SyncedModel
struct PlannedStay: Identifiable, Hashable, Codable, Sendable {
    @Identity let id: ID
    @Synced(.latestEdit) let region: Region
    @Synced(.latestEdit) let arrival: DateWindow
    @Synced(.latestEdit) let departure: DateWindow
}
```

Here each date window moves as one value. Where must still validate the combined stay and its linked neighbors. Preserve Swift value semantics and the ability to create values without a database. Keep SwiftData types, CloudKit identifiers, storage optionality and revision bookkeeping behind the library boundary. [Local contexts](02-local-contexts.md) shows the proposed caller experience.

| Concept | Meaning |
| --- | --- |
| Identity | Which logical object this is. Recreating a deleted entry on the same date must be distinguishable from editing the original. |
| Revision | Opaque evidence of the state the editor observed. Two offline writers can both increment the same counter. |
| Data version | The minimum semantics a reader or writer needs. Separate from the app build, the edit revision and the portable archive format. |
| Change | One deliberate mutation, including a clear or deletion. Retain its identity, original time, author and enough history to distinguish sequential and concurrent edits. |
| Commit | A group of changes that become visible together. A retry carries the original identity. Independent devices need no shared sequence number for unrelated commits. |
| Snapshot | One consistent local view across the reads that produce a result. It cannot establish whether all remote history has arrived. |
| Context | A place to read, observe or stage edits. Only an outer commit makes staged edits durable and visible outside the editing session. |

## What Where actually needs

| Existing behavior | Implication for Mr Sync |
| --- | --- |
| [Planned stays](../../Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift) recheck the preview and select whole revisions. | Combine compatible field edits. Preserve linked moves and explicit exclusions from the preview. |
| [Region setup](../../Where/WhereCore/Sources/Persistence/WhereStore.swift#L393-L429) checks saved choices again. The [full-list setter](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L2364-L2378) deletes omitted rows. | A color change cannot remove a late Ontario selection, an unknown ID or a different symbol. Membership, order and appearance need distinct intent. |
| [Manual days](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1858-L1900) usually replace a complete value. | Adding via Siri must preserve an existing note. Distinguish adding, relabeling, deleting and [restoring GPS](../2026-11-29-region-selection/06-delete-and-restore-gps.md). |
| [GPS corrections](../../Where/WhereCore/Tests/LocationHistoryReaderTests.swift#L7-L124) can arrive before a raw sample. [Check-ins](../../Where/WhereCore/Sources/Devices/RecordingDeviceCheckIn.swift) have one writer. | Keep immutable facts once, layer authored corrections and resets over them, and preserve installation ownership. A missing nickname need not hide a valid sample. |
| [Reset and Replace](../../Where/WhereCore/Sources/Persistence/WhereDataGeneration.swift) start new histories. | Delayed work from a retired generation must stay inert. Preserve global removals and device-local consent. A generation alone cannot identify an account. |

These examples constrain the design. The first experiment uses stays and synthetic records. It does not migrate any of these features. Additional generality belongs in the [Mr Sync roadmap](../../Shared/MrSync/ROADMAP.md).

## Execution order and planning horizon

| Order | Proposed deliverable | When to refine |
| --- | --- | --- |
| 01 | [Replay independent edits and incomplete commits](01-replay.md) | Detail now. A local experiment can reject a representation before we choose a transport. |
| 02 | [Build the local context and observation contract](02-local-contexts.md) | After 01 identifies what a draft, commit and snapshot must retain. |
| 03 | [Compare CloudKit transports](03-transport.md) | Discuss next with the owner. Use the scenarios in 01 for any later trials. |
| 04 | [Adopt Mr Sync in Where](04-where.md) | After 02 and 03 establish a viable local and remote path. |

The numbering separates evidence from adoption. Transport discussion can happen before any implementation. Revisit the order if it changes which local experiment is useful.

## User stories

- **US-01** A traveler edits the same trip on two offline devices and keeps both independent changes after reconnecting.
- **US-02** Someone editing linked stays can cancel a sheet or the whole edit, while another screen always shows coherent saved dates.
- **US-03** A returning traveler can use authorized local history while offline and trust that reconnecting will preserve newer data and respect account changes.
- **US-04** A Where developer can declare how a model behaves without writing a new sync protocol for each feature.

## Requirements

| ID | Behavior | Story | Plans |
| --- | --- | --- | --- |
| R-01 | Preserve typed identity, Swift values and explicit field semantics behind a context API. | US-04 | [02](02-local-contexts.md), [04](04-where.md) |
| R-02 | Emit only net edits, keep authors and handle duplicate delivery, retries and deliberate deletes without losing independent work. | US-01 | [01](01-replay.md), [02](02-local-contexts.md) |
| R-03 | Publish complete, validated commits. Give each observer a coherent initial result and subsequent snapshots, including across nested saves and rollback. | US-02 | [01](01-replay.md), [02](02-local-contexts.md), [03](03-transport.md) |
| R-04 | Preserve unknown compatible data. Prevent incompatible reads, partial reports and destructive older writes, including during rebuild. | US-03 | [01](01-replay.md), [02](02-local-contexts.md), [03](03-transport.md), [04](04-where.md) |
| R-05 | Keep local edits durable and fast to query. Reconstruct the same current state after restart, replay or loss of a derived index. | US-01, US-04 | [02](02-local-contexts.md), [04](04-where.md) |
| R-06 | Isolate accounts, generations, recording authority, extension grants and pending work through transfer, retirement and restart. | US-03 | [03](03-transport.md), [04](04-where.md) |
| R-07 | Demonstrate preservation across real devices, upgrades, backups and recovery before changing production behavior. | US-03 | [03](03-transport.md), [04](04-where.md) |

## Exclusions

- **X-01** Limit the first release to demonstrated Where cases. No general relationship engine, counter library, universal schema migration or second consumer required.
- **X-02** Keep production launch, the separate control record, backups and automatic mirroring unchanged during experiments. No personal data, deployment, zone cleanup or retirement of existing protections.
- **X-03** No implicit deletion from absence, silent exclusion of unsupported data, or expiry of deletion evidence based solely on elapsed time.
- **X-04** No choice of transport, physical database layout, binary codec or final Swift syntax in this design record.

## Research and evidence

- On [main](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L208-L304), an outage after identity verification can permit access. A stalled identity lookup can still block launch. A [successful import](../2026-12-02-where-cloudkit-diagnostics/README.md#what-a-timeline-can-tell-us) describes activity for the store. It cannot confirm one specific edit or a complete first sync.
- Open [#738 at 3a34c6525](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/README.md) adds minimum checks for 13 record families. A [second local container](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift#L126-L164) still wrote a v7 row after the v6 history check and lost it to the delete. Its [isolated launch tests](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/03-offline-launch.md#progress-and-resume-point) exercised local editing and recording with identity pending. A separate test reopened a temporary file. Live transfers and production handoff remain unverified.
- [Binary Protobuf](https://protobuf.dev/programming-guides/proto3/) illustrates retaining unfamiliar fields. Reconstructing a message from known fields can still lose them. Immutable changes let a compatible older writer leave unfamiliar bytes alone. Neither technique explains a new rule that changes what a report means.
- [Event sourcing](https://learn.microsoft.com/en-us/azure/architecture/patterns/event-sourcing) motivates keeping a rebuildable local view. Compare storage growth, rebuild cost and failure recovery before committing to a representation. The target is responsive local use. Measure whether ordinary reads and saves can finish within a couple of milliseconds. No baseline or latency commitment exists yet.

## Questions and resolutions

### Q-01

**Closed · R-01–03, all phases.** December 18 owner discussion. Use **Mr Sync**, keep the first version specific to Where's needs, expose a context from the store and declare model and field behavior on ordinary Swift values. The owner raised nested editing and commit-level observation. The examples above and [02](02-local-contexts.md) propose how those could work. Reviewed for consistency on December 18. Exact APIs remain provisional.

### Q-02

**Open · R-02–04, blocks final policies in 02 and adoption in 04.** Carry forward the [shared-edit decisions](../2026-11-29-region-selection/README.md#decisions-and-review). Compatible changes combine. For competing disconnected edits to the same note or stay field, retain the later original UTC edit and its author. A same-field conflict already visible before Save warrants review. Backup Merge has a separate rule. Use [01](01-replay.md) to show the owner invalid combined dates, a concurrent deletion and an edit, equal-time ties and a clock moving backward. Settle competing whole-day overrides separately under [the manual-day plan](../2026-11-29-region-selection/03-manual-day-edits.md) before adopting that model in 04. The experiment retains the inputs for review.

### Q-03

**Deferred · R-03–07, blocks transport selection and release.** On December 18 the owner asked to discuss direct CloudKit versus automatic mirroring separately. Resume at [03](03-transport.md) with both candidates and the same failure cases. The local experiment assumes neither.

### Q-04

**Open · R-04–07, blocks production and compaction.** What proves a fresh reader has a complete baseline, and when can an offline writer safely return after older history has been retired? Review [#738's outstanding questions](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/README.md#q-04) with [03](03-transport.md) and [04](04-where.md). Retain evidence during the experiment.

## Plan review

December 18, 2026 · source `55705daee`, open #738 at `3a34c6525`. Reviewed the overview, four phases and roadmap together, with executable detail in 01.

- An independent reader asked which readers were compared and what a missing member meant after restart. Clarified the three installations, the unknown-field example, partial delivery and rollback. The reader rechecked the revised pages.
- Independent technical review identified a clock-order counterexample and a missing durability check. Added the three-edit schedule and required recoverable evidence for every acknowledged ID. Clarified restart inputs, first-read completeness and the real sibling-write test. Rechecked the links between those cases and the requirements.
- Only 01 is ready for a local experiment. Phases 02–04 remain outlines. The Swift snippets illustrate an API. No implementation, model check, performance measurement or live sync trial ran for this proposal.

## Review and delivery

[STU-391](https://linear.app/kve/issue/STU-391) · initial proposal `296d6ae5-0ce7-4718-bbfe-19eb8b9a94c3`. The planning PR links this revision and the four phases. Implementation has not started.
