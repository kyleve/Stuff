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
| From there, roll back the sheet commit | Closed | **10 / 10** | 10 / 10 |
| Or cancel the parent | Closed | Closed | 10 / 10 |
| Or save the parent with the sheet commit | Closed | Closed | **12 / 12** |

The last three rows are alternatives. A sheet reads its parent's draft plus its own edits. Accepting the sheet gives the parent **one identifiable commit** containing both dates. The parent can roll back that commit as a unit while keeping its own edits. Canceling the parent discards the entire pending tree. Only the outer save commits to the root. Recheck the confirmed preview first. A newly linked neighbor needs fresh confirmation.

## What the commit tree preserves

In this illustrative example, both editors show the same stay after the sheet closes. The green box shows which edits belong to the sheet. Both dates must roll back together. Spain survives only if the parent changed the destination.

![Both drafts show Spain and March 12. Rolling back the sheet restores both dates to March 10, leaving Spain when the editor changed the region and France when the sheet changed it.](illustrations/commit-tree.svg)

A `Commit` is a first-class value with a stable identity, author, original edit information and dependencies. Its contents can include direct changes and child commits, recursively. The parent keeps each accepted subtree intact. The outer commit encloses the surviving children and its own changes. Wrapping a child never makes its edits newer.

A read can apply that tree to the editor’s baseline to produce a temporary flat snapshot. The reverse is impossible in the example above. Keep the structure for rollback, conflict resolution and sync. Preserve the order of overlapping changes. For example, if the editor adjusts the same field before and after accepting a sheet, two unordered lists of edits and children cannot tell us which value should appear.

Containment answers **what rolls back together**. Dependencies answer **what else must still be true**. For example, after the sheet moves the first departure to March 12, the parent moves that stay’s arrival to March 11. Rolling back just the sheet would put departure on March 10, before the new arrival. [Q-06](README.md#q-06) still needs a rule for that case. Never silently undo unrelated work or publish a broken result.

## Proposed context API

The store owns infrastructure and exposes a root context. Keep reading, observation and editing on contexts. Root reads see committed values. Offer short transactions for actions and child contexts for longer work. A child can observe its own drafts. Existing [WhereStore](../../Where/WhereCore/Sources/Persistence/WhereStore.swift#L62-L68) nested `perform` calls share one transaction and cannot provide this independently cancelable sheet.

Illustrative Swift at the WhereCore boundary. Omitted details include error presentation, cancellation and registration. The proposal leaves domain values immutable. An editor can expose ordinary mutable draft fields.

```swift
let root = store.context
let editor = root.edit()
var trip = try await editor.draft(PlannedStay.self, id: stayID)
trip.region = spain
try editor.update(trip)

let sheet = editor.edit()
try await sheet.apply(confirmedMove)  // Where stages the two dates
let move = try await sheet.save()     // One commit in the editor

if undoMove {
    try await editor.rollback(move)
}
try await editor.save()               // Publish the remaining tree
```

This illustrates the left example with a nonempty sheet. Accepting or rolling back the sheet changes the editor’s observable state in one step. Neither operation changes root readers or queues an upload. An editor-wide rollback discards its own work and accepted children together. Rolling back pending work cannot retract a published commit.

The context remembers the original revision and values. Compare net edits at each save boundary. If the only change is France to Spain and back before the outer save, there is no durable revision, root notification or upload. This holds even if the sheet first committed Spain to the parent. If the dates still change, the outer commit must carry their effects without publishing a region edit for either Spain or France. Saving Spain to the root and then saving France expresses a new choice, even if uploads can be combined. A successful save advances the baseline. A lost reply retries the same operation. A failed save keeps the draft available when its authority is still valid.

If another writer extends the stay, refresh untouched fields and their baselines. If the same field changed before Save, preserve the draft and recheck the preview with the traveler. Apply the same check when a child saves after its parent changed. A known account switch, history replacement or retirement invalidates stale work, including callbacks still in flight.

When disconnected writers have already saved, apply the [declared merge policies](#which-dates-should-survive). They cannot waive the preview checks for an open editor.

A short transaction uses the same commit boundary without a long-lived editor. In this illustrative sketch the caller has already confirmed a linked move. The transaction must still validate that preview before committing.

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

## Which dates should survive?

Both devices start with March 1–10. The phone changes arrival at 09:00 UTC. The offline tablet changes departure at 10:00 UTC. In both examples the tablet validated March 1–8. The dates below are the proposed outcomes for an isolated stay.

| Phone saved | Tablet saved | Independent field choices | Publish on every reader |
| --- | --- | --- | --- |
| March 5–10 | March 1–8 | March 5–8 is valid | **March 5–8** from both devices |
| March 9–10 | March 1–8 | March 9–8 is invalid | **March 1–8** from the later date edit |

Always choosing a whole range would lose March 5 in the first row. Keeping whichever valid edit arrived first left devices disagreeing in [phase 01](experiment-results.md#two-unresolved-outcomes). The proposed fallback chooses the latest eligible, valid pair the author saw when saving a date. An unrelated region change at 11:00 neither advances that pair's time nor gets rolled back with the dates.

### One policy interface

In the [model declaration](README.md#what-crosses-the-boundary), `Dates` holds an arrival window and a departure window. Each is an exact day or a range whose bounds move together. A conflict group controls which values can be selected together. A commit controls which effects become visible together and can span several such groups and stays.

CloudSyncKit checks ownership, compatibility and dependencies before invoking a policy. It removes superseded edits from contention, keeps relevant concurrent alternatives and prepares a read-only `MergeContext<Value>`. A policy sees the proposed field choices and eligible authored candidates with original times, authors and revisions. A grouped candidate includes the other window the editor validated.

In the second row, the proposed pair is March 9–8. The authors validated March 9–10 and March 1–8. The tablet’s 10:00 departure edit wins the pair under `.latestEdit`. March 1 is no longer a contender for arrival on its own, yet remains part of that pair with its original revision and author.

The proposal may contain reversed dates, so evaluate it as a pair of windows before constructing a validated `PlannedStay`.

**Executing the merge is the only customization point.** A `MergePolicy<Value>` is a reusable rule. Built-in and custom policies take the same context and return a `MergeResolution<Value>` selecting supplied candidates or their existing fields. For example, the standard rule could use the same operation available to WhereCore. This is illustrative Swift.

```swift
extension MergePolicy {
    static func mergeIfValid(
        validating isValid: @escaping @Sendable (Value) -> Bool,
        otherwise fallback: Self
    ) -> Self {
        .custom { context in
            if isValid(context.merged.value) {
                return .use(context.merged)
            }
            return fallback.resolve(context)
        }
    }
}
```

| Standard rule | Selection |
| --- | --- |
| `.latestEdit` (default), `.earliestEdit` | Choose the later or earlier original UTC edit among the remaining candidates. For an exact tie prefer the greater original commit ID shared by the linked edits. Nesting cannot replace it with the parent's ID. |
| `.maximum`, `.minimum` | Select an existing extreme of a comparable value. |
| `.preferNonNil` | Prefer populated optional values among concurrent alternatives. An observed, deliberate clear supersedes the previous value before this comparison. |
| `.mergeIfValid(validating:otherwise:)` | Use the proposed combination if valid. Otherwise run the supplied fallback on the authored alternatives. |
| `.custom` | Supply a deterministic domain rule with the same restricted inputs and outputs. |

**Policies compose in two ways.** A fallback can itself be a policy chain. Each preference in a chain narrows the choices, passing ties to the next rule. For example, a hypothetical Where rule could prefer pairs with two exact windows and use recency to settle ties.

```swift
let preferExact = MergePolicy<Dates>.prefer {
    $0.arrival.isExact && $0.departure.isExact
}
let fallback = preferExact.then(.latestEdit)
```

If neither pair is exact, both remain eligible. If only one is exact, a later approximate pair cannot re-enter consideration. This illustrates composition. The proposed stay fallback above uses recency alone. A policy may also combine existing fields from different inputs, as in March 5–8. It cannot turn an arrival on March 9 into a new departure on March 9, issue a new revision or discard evidence.

### What must hold across retries?

- Give each policy the same ordered set for the same evidence, including the [clock rollback](experiment-results.md#when-a-lost-edit-matters). Folding pairs in delivery order can discard a later winner. Require deterministic, side-effect-free rules independent of local time, device identity and arrival order. Check custom rules with permutations and duplicates.
- CloudSyncKit checks that every selection came from the offered inputs. Preserve each field's original identity, author and time, including the unchanged March 1. Retain evidence of the competing March 9 edit so a retry cannot revive it. A derived selection produces no new authored write.
- After a reader resolves both edits to March 1–8, let the traveler extend only the departure to March 12. Expect **March 1–12**, even after restart and a late copy of the rejected March 9 arrival. March 9–12 would now be valid, but the traveler left March 1 untouched. The new edit must remember which alternatives the editor saw resolved, separately from the original authorship of March 1. Check that a genuinely concurrent edit the reader never saw still competes.
- Validate the complete result with Where's declared constraints, including linked neighbors. If a required value is unavailable, stage the work and request it. If every choice fails validation even with complete evidence, preserve the conflict for Where to resolve. Keep the last authorized snapshot or report unavailability. Publish a valid group atomically and notify observers only after durable application.
- Start with March 1–10 and 10–20. The phone moves the shared day to 12. The offline tablet later changes the second departure to 11. Falling back to 10–11 for that stay alone would leave 12 / 10. Both stays would be individually valid, yet the phone's confirmed move would be split. Require a coherent result for the whole move or keep it staged. Repeat with the neighbor explicitly excluded in the phone's preview. Then the phone changes only the first stay's departure, so 12 / 10 is intentional.
- Replay both rows in either order, with separate and combined uploads, after restart and on an empty reader. Require identical dates and provenance. Repeat with a later region edit and a custom preference with and without ties. Verify that a policy cannot bypass validation or create a value. [03](03-transport.md#compare-the-same-outcomes) checks mixed app versions and whether the inputs survive transmission.

## What did the traveler delete?

A traveler explicitly deletes a planned stay on the phone at 09:00. At 10:00 the offline tablet extends that same stay without seeing the deletion. The actions are concurrent because neither device had seen the other's action. **The stay remains deleted**, even though the tablet recorded a later time.

The proposed `.deleteWins` default applies to a deliberate deletion of that object ID committed by an authorized writer. WhereCore identifies what the traveler removed. CloudSyncKit records a tombstone for that identity and resolves the conflict before selecting live fields. Choosing a field from the tablet cannot recreate the stay. If a deletion arrives while the editor is open, a stale Save cannot restore the deleted ID. Recreating the same trip uses a fresh ID.

These are requirements for CloudSyncKit. Today's [manual-day swipe](../2026-11-29-region-selection/06-delete-and-restore-gps.md) can also reset GPS corrections, and [untracking](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L2273-L2285) can affect past reports.

| Action | Required result after sync |
| --- | --- |
| [Delete the stay](../../Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift#L86-L92) | The tombstone for the old ID. A replacement with identical dates and a new ID remains visible. |
| [Delete a manual entry](../2026-11-29-region-selection/06-delete-and-restore-gps.md) | Keep the underlying GPS observations and corrections. Restore to GPS is a separate command. |
| [Remove a primary region](../2026-11-29-region-selection/02-retain-deselected-regions.md) | The phone removes France while the tablet adds Ontario. France leaves the primary list. Past and future visits to France still count, and Ontario stays on the list even after a retry. |

A missing row or a storage cleanup supplies no evidence that the traveler requested a deletion. A [conditional removal](../../Shared/CloudSyncKit/ROADMAP.md#when-the-last-accommodation-disappears) depends on whether its condition still holds after merging.

Test both delivery orders, duplicate attempts, restart, and a new reader with only the current records and a verified baseline. Require the same visible result and original deletion identity. Replay both the old delete and edit after recreation. Check that a linked save cannot expose a partial change to a neighbor. Run the [compatibility checks](03-transport.md#compare-the-same-outcomes) before resolving the conflict. The [phase 01 replica](experiment-results.md#two-unresolved-outcomes) held the competing inputs and left the outcome undecided.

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

An import context stages incoming fragments durably across downloads and restarts. Resolve dependencies, apply the declared policies and validate the complete result before committing it to the root through the same atomic publication path as a local save. Preserve the original identities and external origin. Replaying a download cannot create a fresh local edit or echo an upload. Keep network waits outside the storage transaction.

A later complete [move to the 14th](01-replay.md#which-states-can-a-reader-see) may cover both changes. Otherwise request missing data and surface a recovery path. A timeout cannot justify publishing 12 / 10. Receiving both pieces alone cannot establish a fresh reader's baseline.

## Save current values and pending work together

Try a single local-only SwiftData store. Make each outer save durable in one transaction across types, including the commit tree, values, field revisions, tombstones and pending exports. A successful save can then notify readers once even if the network remains unavailable. Failure leaves the prior state intact. Keep incomplete imports staged across restart. Apply verified updates together without echoing them back.

Replay both [identical drafts](#what-the-commit-tree-preserves) with and without rollback. Check the child's stable ID across a retried sheet save, the parent’s independent edits, both dates at every observation and one atomic root publication for a nonempty save. Retry the original sheet save after rolling it back while the parent is still open. The late retry must not reinsert the child. A canceled parent or a fully reverted draft must leave no export. Verify that a failed outer save preserves the pending tree for a safe retry.

Check two ways that keeping a tree could change the result by accident.

- **Reversion.** Let the sheet choose Spain and move both dates. Change Spain back to France in the parent before saving. The dates survive, but the region is unchanged from the outer baseline. Give a disconnected tablet an earlier edit to Italy. Require Italy and 12 / 12 after merge. Emitting a newer France would lose Italy.
- **Equal times.** Repeat [the two competing moves](01-replay.md#when-two-moves-tie) as child commits. Give the enclosing commits IDs that sort in the opposite order to the children. The same original move must win both endpoints, regardless of how each editor wrapped it.

Check interruption on either side of saving and combining queued work, including a late acknowledgement for the replaced upload. Reopen the file and verify every accepted edit or its successor. Rebuild indexes from current data. Keep pending work intact. Requiring an entire commit log to recover would defeat [the proposed representation](README.md#what-survives-many-saves).

Repeat [01's measurements](01-replay.md#what-grows-with-each-save) using disposable files with explicit URLs and sync disabled, following [TemporaryHistoryStore](../../Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift#L150-L179). Measure the database and sidecars at the same lifecycle point. Report cold open, linked reads, durable save latency, observation delay, memory and disk growth. Include five years of synthetic hourly GPS samples and repeated corrections. Store immutable samples and attachment bytes once where possible.

## Refinement and resume point

December 20 · outline only. Verify the [Q-02](README.md#q-02) date and deletion decisions on disk. Establish how to recover both validated date pairs from compacted records and measure the extra cost. Repeat [the four-date recovery](experiment-results.md#why-a-valid-save-can-get-stuck) on disk. Verify that a snapshot preserves concurrent candidates and the revisions of fields used for validation. Compare with the [in-memory baseline](experiment-results.md#revision-cost) and measure how requirements grow as neighbors change.

Identify the smallest Where editor and query that exercise the contract. Verify sibling writes through commit, a delayed child, the canceled parent, subscription races, retries and reopening a temporary file. Repeat [#738's competing save](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift#L126-L164) on disk. A v6 writer prepares to delete a row. A second writer saves a v7 change to it after the v6 writer's final check but before its delete commits. Reopen the file. Verify the raw v7 payload and requirement survive together, a v6 reader cannot use incompatible data, and retrying cannot reapply the delete. A pre-save check alone failed this test in #738.

When adding the library, follow the [target contract](../../.agents/references/targets.md#targets) and [module documentation rules](../../.agents/references/repository-docs.md). Keep declarations in `Shared/CloudSyncKit`, register the library in `Package.swift` and ordinary tests in `Tests/Project.swift` and `TestSuites.swift`. Decide the macro implementation and physical store after measuring. No app rollout here.

[US-01–04 · R-01–05](README.md#requirements) · [X-01–04](README.md#exclusions)
