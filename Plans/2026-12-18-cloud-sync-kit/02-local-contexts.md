# 02. Edit and observe consistent local state

**Status** `outline` · **Depends on** [01 · Versioned objects](01-replay.md) · [Overview](README.md) · [STU-391](https://linear.app/kve/issue/STU-391)

A traveler opens a stay editor, changes a date in a sheet, accepts the sheet and then cancels the editor. The calendar should never show that change. If the traveler instead saves the editor, every affected stay should appear together and survive a restart, even while iCloud is unreachable.

## One save, two stays

The current [preview](../../Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift) can move a unique neighboring stay that shares an exact endpoint. Suppose the traveler confirms moving the shared travel day from March 10 to March 12. The table shows the proposed visibility. Read each pair as **first stay’s departure / next stay’s arrival**, in March.

| Action | Sheet | Parent editor | Calendar and other committed readers |
| --- | --- | --- | --- |
| Open both editors | 10 / 10 | 10 / 10 | 10 / 10 |
| Move the linked day | **12 / 12** | 10 / 10 | 10 / 10 |
| Accept sheet | Closed | **12 / 12** | 10 / 10 |
| Cancel parent | Closed | Closed | 10 / 10 |
| Alternatively, save parent successfully | Closed | Closed | **12 / 12** |

A child reads its parent's pending values plus its own edits. Saving it merges only into its parent. Cancel discards its pending changes. The outer save rechecks the affected neighbors against the confirmed preview. A newly linked neighbor needs fresh confirmation. This borrows [Core Data's child save semantics](https://developer.apple.com/documentation/coredata/nsmanagedobjectcontext) while keeping the editing session independent of an open storage transaction.

## Proposed context API

The store owns infrastructure and exposes a root context. Keep reading, observation and editing on contexts. Root reads see committed values. Offer short transactions for actions and child contexts for longer work. A child can observe its own drafts. Existing [WhereStore](../../Where/WhereCore/Sources/Persistence/WhereStore.swift) nested `perform` calls share one transaction and cannot provide this independently cancelable sheet.

Illustrative Swift at the WhereCore boundary. Omitted details include error presentation, cancellation and registration. The proposal leaves domain values immutable. An editor can expose ordinary mutable draft fields.

```swift
let root = store.context
let editor = root.edit()
let sheet = editor.edit()
var draft = try await sheet.draft(PlannedStay.self, id: stayID)
draft.region = selectedRegion
try sheet.update(draft)
try await sheet.save()     // Merge into the editor
try await editor.save()    // Commit after Where validates the preview
```

The context remembers the original revision and values. Compare net edits at save time. Changing France to Spain and back before Save produces no revision, notification or upload. Saving Spain first and then saving France expresses a new choice, even if uploads can be combined. A successful save advances the baseline. A lost reply retries the same operation. A failed save keeps the draft available when its authority is still valid.

If another writer extends the stay, refresh untouched fields and their baselines. If the same field changed before Save, preserve the draft and recheck the preview with the traveler. Apply the same check when a child saves after its parent changed. A known account switch, history replacement or retirement invalidates stale work, including callbacks still in flight.

For edits made while disconnected, merge independent fields automatically. For competing edits to one field, keep the later original edit and its author. [Q-02](README.md#q-02) still covers invalid date combinations and an edit racing a deletion.

A short transaction can stage changes to multiple values without saving them separately. In this illustrative sketch the caller has already confirmed a linked move. The transaction must still validate that preview before committing.

```swift
try await root.transaction { context in
    var first = try context.draft(PlannedStay.self, id: firstID)
    var next = try context.draft(PlannedStay.self, id: nextID)
    first.departure = newBoundary
    next.arrival = newBoundary
    try context.update(first)
    try context.update(next)
}
```

## Observe a result across types

```swift
let summaries = root.observe { snapshot in
    let stays = try snapshot.fetch(PlannedStay.self)
    let home = try snapshot.fetch(HomeRegion.self)
    return PlanningSummary(stays: stays, home: home)
}
```

This sketch uses illustrative query types. Deliver an initial result and subsequent relevant snapshots without missing an intervening update during subscription. Capture all reads for one result at the same local revision. Include inserts and removals that change query membership. Recomputing after every commit is sufficient initially. A slow observer may skip superseded snapshots if it catches up to a complete one. Preserve separate local and external origins for [Where's reconciliation](../../Where/WhereCore/README.md#persistence--writes).

Use typed references and declared requirements where Where needs them. A missing required member or dependency keeps a commit staged. Report what is pending, retain the last safe result when permitted and allow unrelated complete work. On a first read without a safe result, show unavailability. Genuinely incompatible active data still triggers the existing lockout. An optional profile can arrive later without suppressing a valid GPS sample. Missing, explicitly cleared and deleted are distinct states.

Illustrative delivery of the same linked move from another device, assuming both versions are supported and access is still valid.

| Received so far | Calendar with an earlier safe result | New reader without a baseline |
| --- | --- | --- |
| Only the first change | 10 / 10, update pending | Waiting for history |
| Restart, still missing the second | 10 / 10, update pending | Waiting for history |
| Both changes, verified dependencies and [complete initial baseline](03-transport.md) | **12 / 12** | **12 / 12** |

A later complete [move to the 14th](01-replay.md#which-states-can-a-reader-see) may cover both changes. Otherwise request missing data and surface a recovery path. A timeout cannot justify publishing 12 / 10. Receiving both pieces alone cannot establish a fresh reader's baseline.

## Save current values and pending work together

Try a single local-only SwiftData store. Make each outer save durable in one transaction across types, including all values, field revisions, tombstones and pending exports. A successful save can then notify readers once even if the network remains unavailable. Failure leaves the prior state intact. Keep incomplete imports staged across restart. Apply verified updates together without echoing them back.

Check interruption on either side of saving and combining queued work, including a late acknowledgement for the replaced upload. Reopen the file and verify every accepted edit or its successor. Rebuild indexes from current data. Keep pending work intact. Requiring an entire commit log to recover would defeat [the proposed representation](README.md#what-survives-many-saves).

Repeat [01's measurements](01-replay.md#what-grows-with-each-save) using disposable files with explicit URLs and sync disabled, following [TemporaryHistoryStore](../../Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift#L150-L179). Measure the database and sidecars at the same lifecycle point. Report cold open, linked reads, durable save latency, observation delay, memory and disk growth. Include five years of synthetic hourly GPS samples and repeated corrections. Store immutable samples and attachment bytes once where possible.

## Refinement and resume point

December 19 · outline only. Before refining the API, decide [reversed dates and concurrent deletion](experiment-results.md#two-unresolved-outcomes). Repeat [the four-date recovery](experiment-results.md#why-a-valid-save-can-get-stuck) on disk. Verify that a snapshot preserves concurrent candidates and the revisions of fields used for validation. Compare with the [in-memory baseline](experiment-results.md#revision-cost) and measure how requirements grow as neighbors change.

Identify the smallest Where editor and query that exercise the contract. Verify sibling writes through commit, a delayed child, the canceled parent, subscription races, retries and reopening a temporary file. Repeat [#738's competing save](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift#L126-L164) on disk. A v6 writer prepares to delete a row. A second writer saves a v7 change to it after the v6 writer's final check but before its delete commits. Reopen the file. Verify the raw v7 payload and requirement survive together, a v6 reader cannot use incompatible data, and retrying cannot reapply the delete. A pre-save check alone failed this test in #738.

When adding the library, follow the [target contract](../../.agents/references/targets.md#targets) and [module documentation rules](../../.agents/references/repository-docs.md). Keep declarations in `Shared/CloudSyncKit`, register the library in `Package.swift` and ordinary tests in `Tests/Project.swift` and `TestSuites.swift`. Decide the macro implementation and physical store after measuring. No app rollout here.

[US-01–04 · R-01–05](README.md#requirements) · [X-01–04](README.md#exclusions)
