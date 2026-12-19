# 02. Edit and observe a consistent local history

**Status** `outline` · **Depends on** [01 · Replay](01-replay.md) · [Overview](README.md) · [STU-391](https://linear.app/kve/issue/STU-391)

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

The context remembers the original revision and values. Compare net edits at save time. A field changed and undone produces no operation. A no-op save produces no history, notifications or upload. A successful save advances the baseline. A lost reply retries the same operation. A failed save keeps the draft available when its authority is still valid.

If another writer extends the stay, refresh untouched fields and their baselines. Preserve a locally edited field and surface an intervening different value for review. Apply the same check when a child saves after its parent changed. A known account switch, history replacement or retirement invalidates stale work, including callbacks still in flight. [Q-02](README.md#q-02) covers true concurrent conflicts.

## Observe a result across types

```swift
let summaries = root.observe { snapshot in
    let stays = try snapshot.fetch(PlannedStay.self)
    let home = try snapshot.fetch(HomeRegion.self)
    return PlanningSummary(stays: stays, home: home)
}
```

This sketch uses illustrative query types. Deliver an initial result and subsequent relevant snapshots without losing a commit during subscription. Capture all reads for one result at the same local revision. Include inserts and removals that change query membership. Recomputing after every commit is sufficient initially. A slow observer may skip superseded snapshots if it catches up to a complete one. Preserve separate local and external origins for [Where's reconciliation](../../Where/WhereCore/README.md#persistence--writes).

Use typed references and declared requirements where Where needs them. A missing required member or dependency keeps a commit staged. Report what is pending, retain the last safe result when permitted and allow unrelated complete work. On a first read without a safe result, show unavailability. Genuinely incompatible active data still triggers the existing lockout. An optional profile can arrive later without suppressing a valid GPS sample. Missing, explicitly cleared and deleted are distinct states.

Illustrative delivery of the same linked move from another device, assuming both versions are supported and access is still valid.

| Received so far | Calendar with an earlier safe result | New reader without a baseline |
| --- | --- | --- |
| Only the first change | 10 / 10, update pending | Waiting for history |
| Restart, still missing the second | 10 / 10, update pending | Waiting for history |
| Both changes, verified dependencies and [complete initial baseline](03-transport.md) | **12 / 12** | **12 / 12** |

If the second piece never arrives, request the missing data and surface a recovery path. A timeout cannot justify publishing 12 / 10. Receiving both pieces alone cannot establish a fresh reader's baseline.

## Store the history and the current result

Keep immutable changes and an indexed, rebuildable current view as two logical representations. Try one local database so a commit, its processed ID, pending export and updated rows can become durable together. Notify only after success. Imports use the same validation and projection rules without echoing uploads. If atomicity cannot be provided, demonstrate recovery across every interruption before adoption.

Measure a single-stay fetch and save, linked query, cold rebuild, on-disk growth and observation delay with fixed data, device, build and units. Include a year of hourly samples and repeated corrections. Compare incremental updates with a complete rebuild for identical results. Store immutable samples and attachment bytes once where possible. Never discard unsent work to repair the view.

## Refinement and resume point

December 18 · design only. After 01, review the model with [Q-01 and Q-02](README.md#questions-and-resolutions). Identify the smallest Where editor and query that exercise the contract. Verify sibling writes through commit, a delayed child, the canceled parent, subscription races, retries and reopening a temporary file. Repeat [#738's competing save](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift#L126-L164) with a second writer committing a v7 change after the last local check. Reopen the file. Verify the raw v7 payload and requirement survive together, a v6 reader cannot use incompatible data, and replay does not reapply the delete. A pre-save check alone failed this test.

When adding the library, follow the [target contract](../../.agents/references/targets.md#targets) and [module documentation rules](../../.agents/references/repository-docs.md). Keep declarations in `Shared/MrSync`, register the library in `Package.swift` and ordinary tests in `Tests/Project.swift` and `TestSuites.swift`. Decide the macro implementation and physical store after measuring. No app rollout here.

[US-01–04 · R-01–05](README.md#requirements) · [X-01–04](README.md#exclusions)
