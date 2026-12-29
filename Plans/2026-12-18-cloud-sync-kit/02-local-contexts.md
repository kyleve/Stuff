# 02. Edit and observe consistent local state

**Status** `outline` · **Depends on** [01 · Versioned objects](01-replay.md), [01a · Compaction](01a-compaction.md) and [01b · Equivalence](01b-equivalence.md) for refresh and retention checks · [Overview](README.md) · [STU-391](https://linear.app/kve/issue/STU-391)

## Summary

A sheet can change two stays while the parent editor holds an earlier destination edit, and a background sync can change what the traveler is about to confirm.

1. **Design the API from Where’s point of view.** Decide how a developer declares a model, reads it and edits it before choosing how CloudSyncKit stores it.
2. **Choose when to share an edit.** A reader can open a new editor. Give passive summaries only their query results or observations. Controls bound to the same stay in one edit context share unsubmitted input. An independent form edits in a child and saves one reversible commit into its parent. A change to the decision on screen requires fresh confirmation. Only the outer save makes the trip durable and visible to the calendar.
3. **Keep independent edits and linked decisions together.** WhereCore declares which fields can merge, which must move together and how to handle an invalid result. CloudSyncKit checks those rules at every commit.
4. **A reader follows its source. A snapshot holds one revision.** An editor’s reader advances with valid input. Direct editor queries include unfinished input. Request editable copies explicitly. Ordinary reads require valid values. Retained views keep the values they captured. New root reads see a committed change or its effect on availability. An editor can keep its earlier view until it advances. The same queries support observation and declared calculation inputs.
5. **Keep work safe across interruptions.** Save current values and pending transfers together. A phone and tablet each keep their own save order across restarts. Recheck access through the write and reject an edit whose account or history has been retired.
6. **Compare local stores behind that API.** Try the same trip edit and GPS query with local-only SwiftData and with SQLite directly. Check what survives a restart before comparing cost.

Both [the public API](README.md#q-09) and [the local store](README.md#q-12) are open. The [first measurements](experiment-results.md#in-memory-timing) used in-memory copies.

## Review focus

- [What Where should write](#design-the-public-api-first) Which parts of SwiftData’s programming model would we want even if the database changed?
- [A move followed by three GPS fixes](#how-can-a-caller-follow-publication) Can the move be confirmed while a wait for the original pair is still pending? What must Settings count?
- [Editing from a reader](#where-does-a-new-editor-save) Why should Reset restore France after a sheet saves the dates if the traveler chose Spain without submitting it? What changes if the parent staged Spain first?
- [A date changes during confirmation](#what-if-the-prompt-is-out-of-date) Can the UI explain what changed even if the traveler taps Confirm before an update arrives?
- [Which errors can a read throw?](#which-errors-can-a-read-throw) The Spain list can show a stay with unfinished dates. Can a caller see that the forecast needs a valid stay and recover on the next edit?
- [A neighbor arrives during editing](#when-does-a-snapshot-advance) Which stay should a late lookup find? Advancing to newer data must preserve what the traveler typed and recheck what they confirmed.
- [Spain twice](#when-does-an-assignment-create-an-edit) A binding writes Spain onto an old copy after the editor accepted France. Why must the editor keep France?
- [Reset or Undo?](#what-does-reset-restore) After the sheet moves the trip to March 12, can the traveler discard a private March 11 and still undo the move?
- [One query for three uses](#one-query-for-three-uses) Which readers should refresh when France leaves the primary list? The picker changes and past visits still count.
- [A saved region’s lifetime](#can-the-compiler-prevent-a-direct-delete) Can a generic helper delete settings that must survive? A device may have no local visits yet.
- [A correction before its point](#can-one-query-supply-the-ids-for-another) Can we express this lookup without giving a calculation access to unrelated data? Watching only the current matches would miss the first point.
- [The same save in two stores](#compare-local-stores) What work would each choice leave to CloudSyncKit? A fast save that loses the queued edit after restart fails the comparison.
- [Relationship counts](#how-many-members-can-a-relationship-have) Can a caller tell that `.local` applies at save time? Two valid offline removals can leave a list below its minimum.
- [The same draft, two rollback results](#what-the-commit-tree-preserves) Who changed the destination? Undo must keep the parent’s earlier work.
- [Choosing the current context](#which-context-does-a-model-method-use) Can a callback from a closed preview write into the parent? It may still hold the old task-local value.
- [Registering the schema](#describe-the-sync-model) How would an omitted child be detected before opening a store? A missed type could make a valid account look incomplete.

## Design the public API first

[Q-09](README.md#q-09) starts with the Swift we want to write in WhereCore. Borrow familiar ideas from SwiftData where they help, such as declarative models and contexts. WhereCore owns ordinary Swift values. CloudSyncKit supplies the context and query types. A developer should be able to construct a stay and validate its dates without opening a database.

Review [WhereDatabase.swift](WhereDatabase.swift) and [WhereModel.swift](WhereModel.swift) together. In the edit below, the traveler changes France to Spain in the parent editor, then uses a sheet to move a day shared by two stays. The behavior should hold whichever Swift spelling we choose.

- **[Declare a stay](WhereModel.swift#L65-L81).** `@SyncedModel(.mergeable, deletion: .deleteWins)` lets the Swift value keep an independent destination edit when another device changes the dates.
- **[Open a history](WhereDatabase.swift#L113-L131).** `try await store.open()` returns a verified root after any required migration. Where rechecks the session and grants access before reading.
- **[Show a trip](WhereModel.swift#L192-L215).** Use one `planningSnapshot` query for both `read` and `observe` on the selected reader. Stays and the home region come from one snapshot. Observation supplies its own first result, including [availability](#observe-a-result-across-types).
- **[Change the destination](#when-does-the-editor-see-spain).** Call `editable()` on the stay’s snapshot. In this example the parent stages Spain before opening the sheet. The sheet can also [start from a valid private edit](#where-does-a-new-editor-save).
- **[Bind the destination picker](#what-should-a-swiftui-control-bind-to).** Use the same editor for controls that should change together. Open a child when a form needs its own Save and Cancel.
- **[Undo the shared day](#proposed-context-api).** `try await editor.undo(move)` reverts both dates. Spain remains in the parent editor until the traveler saves or cancels.
- **[Read a day of GPS history](WhereModel.swift#L382-L396).** `rawInput(in:from:)` returns the day’s samples and their corrections, even if a correction arrived months later.

Which parts should the developer declare once? Try [registering the model](#describe-the-sync-model) explicitly and by following ownership from `Account`. Compare [passing a context with scoped lookup](#which-context-does-a-model-method-use) during the move. Agree on the calls and results before [comparing stores](#compare-local-stores). If a different database forces Where to rewrite a model or query, bring that constraint back to the API review.

When a choice seems natural for stays, try [an independent app model](README.md#q-21) against the same API. Can its developer describe the intended behavior using the public declarations and ordinary context operations? Identify any step that assumes Where’s ownership tree or date rules.

## When does a snapshot advance?

The phone reads a stay that ends on March 10. The tablet moves that departure and the next stay’s arrival to March 12 in one save. The phone receives the change before looking up the second stay for the first time. Mixing the old departure with the latest arrival would leave March 11 uncovered even though both devices had a stay that day.

**Keep a snapshot on one local revision for as long as its reader holds it.** In this example S42 and S43 name two complete views on the phone. The editor keeps S42 while the calendar follows incoming saves.

| What the phone reads | Departure | Arrival |
| --- | --- | --- |
| First lookup on S42 | March 10 | Still unloaded |
| First lookup of the neighbor on S42 after sync | March 10 | **March 10** |
| A fresh calendar read on S43 | March 12 | **March 12** |
| Editor after Show Latest Changes | March 12 | **March 12** |

Like a Git revision, the identifier answers “which state did I read?” It identifies the local result of applying a set of [commits](#what-each-revision-tells-us). One writer’s last commit ID cannot identify a merge of two writers. Membership, unresolved work and result availability also matter. An editor’s snapshot captures its live inputs, staged edits and accepted children together. A later binding change can give the next snapshot a new local read revision without producing a commit. Two editors can share the same committed history and show different trips.

Advancing selects a new immutable snapshot. Another reader holding S42 can finish there. Creating, advancing or releasing a reader produces no synced commit. A local read revision alone gives no right to reopen a retired history or recover any past state by ID.

### Follow a relationship without loading its members

[Account](WhereModel.swift#L22-L38) holds a typed `Reference` for a single target. A `Members` value identifies a collection without listing even its IDs. Ownership, optionality and [deletion rules](#how-long-does-a-saved-region-live) still come from the declaration. Following a path builds a query. The snapshot supplies the version when executing it.

In this [Q-09](README.md#q-09) example, `editor` is an `EditContext`. The caller can wait between pages. `requireCurrent()` asks for a complete answer on the captured revision. S42 still qualifies after S43 arrives.

```swift
let view = try await editor.snapshot()
let stays = Query(Account.self, id: .primary)
    .follow(\.plannedStays)
    .members(\.stays)
    .sorted(by: \.arrival.earliest, then: \.id.rawValue.uuidString)
let first = try await view.read(stays.page(size: 50)).requireCurrent()

if let cursor = first.next {
    let more = try await view.read(stays.page(size: 50, after: cursor)).requireCurrent()
    // Append only if this list still displays the original view.
}
```

Break ties by stable identity, as in the [calendar query](WhereModel.swift#L206-L214). Bind the cursor to the query, ordering and read revision. Reject reuse on another view. Restart the list on advance and drop any late page from S42. An unloaded or unavailable relationship never establishes an empty collection.

Counts, existence checks and single-member lookups can run without fetching a full collection. For a [departure-only preview](WhereModel.swift#L170-L190), use the view from before the date edit to fetch the selected stay and the stays whose arrival matches its original departure. Where’s existing rule still checks for a unique, exact neighbor.

The proposed `ReadSnapshot` is the retained view. A `Snapshot<PlannedStay>` carries one value and the evidence needed to [start editing](#when-does-the-editor-see-spain). Keep the view when later navigation needs it. A plain row, ID or detached copy cannot silently consult the latest store. A temporary `ReadScope` inside a read or [preview](#which-context-does-a-model-method-use) expires with that operation. Capturing a helper cannot extend its authority.

On an editable copy, record relationship changes by identity. For example, `regions.primary.remove(france)` removes a link and `regions.primary.insert(italy)` adds one. Neither needs to load every region. A partially loaded page cannot replace the collection.

Capture membership and revision evidence for those two IDs from the original view. If the copy lacks that evidence, use the retained view to look it up before staging. When neither is available, require a fresh review. Guessing from a partial page or today’s membership could undo someone else’s change. Preserve other links and validate the [complete count](#how-many-members-can-a-relationship-have) at commit. A snapshot taken after staging sees both edits. A previously retained snapshot sees neither.

### Advance an editor with work in progress

Where chooses when to follow new data. The calendar can follow each observation automatically, including changes to [pending or unavailable](#observe-a-result-across-types). An editor can offer **Show Latest Changes**. To advance, read the latest authorized state, reconcile staged work with it and install the resulting view in one step. Keep the originals behind deliberate edits and the [undo tree](#what-the-commit-tree-preserves). A background refresh cannot confirm a change on the traveler’s behalf.

For example, keep a staged destination of Spain when March 12 arrives. If the tablet changed France to Italy instead, keep Spain for review. If a new neighbor changes a confirmed move, keep the pending work and [refresh the proposal](#how-can-the-editor-retry-an-accepted-move). A failed advance leaves the old view and input intact while access remains valid.

Protect edits made while a refresh is in flight. Start a refresh while the shared [observable](#what-should-a-swiftui-control-bind-to) shows France. Choose Spain in one screen and let the refresh finish. Keep the proposal and its original destination revision on both screens, even if the editor’s last accepted revision still matches the request.

Save still checks the latest state in the write transaction, even when the traveler never requests a refresh. An old snapshot can show which neighbors the traveler saw. It cannot authorize a move against a neighbor who arrived later.

### Release the last reader

Expect most views to live for minutes or hours. Some will live longer. The [store comparison](#compare-local-stores) must account for outstanding readers without imposing a normal time limit. Release local history kept solely for a view after its last holder and in-flight read finish. Other views, pending edits and [checkpoint requirements](03-transport.md#retire-a-whole-commit-tree) can still need some of that data.

[Loss of access](#check-access-before-editing) takes precedence. Check access on delayed reads and before delivering results. If the view is invalid, report the failure and require a new authorized view. Never silently read at the latest revision. Which exceptional resource limits could end an otherwise authorized view remains open.

Start a page read, revoke its opening and reopen the same account before delivery. The original read must fail. Once in-flight work drains, holding the invalid view cannot keep the [discarded files](#discarding-an-accounts-local-copy) alive.

## One query for three uses

A traveler makes France [non-primary](#how-long-does-a-saved-region-live). [The settings for France](WhereModel.swift#L405-L418) still exist and the Account itself may have the same revision. Watching either object alone could leave France marked as primary. The [settings record and primary link](#how-long-does-a-saved-region-live) have different lifetimes. A subscription to every region edit would also wake the France membership check when someone just changed Italy’s color.

A `Query` describes a typed read starting from an ordinary object such as [Account](#who-owns-a-stay). It holds no live context or result. A context can answer it once or observe it over time. [Fresh editor reads](#what-does-the-child-read-before-save) include unsaved input. Root reads see committed values. A **derivation** uses the same queries to declare the inputs for a calculation whose result CloudSyncKit saves.

Illustrative Swift for [Q-09](README.md#q-09). Each use of `attributionIDs` below is independent. Observation includes its own first result.

```swift
let account = Query(Account.self, id: .primary)
let regions = account.follow(\.regions)
let primary = regions.members(\.primary)
let franceIsPrimary = primary.contains(id: .france)
let attributionIDs = regions.members(\.settings).ids()

let result = try await context.read(attributionIDs)
let updates = context.observe(attributionIDs)

let attribution = GPSRegionAttribution.derive(
    sample: account.follow(\.gpsRecording).members(\.samples).element(id: sampleID),
    trackedRegions: attributionIDs,
    rules: matchingRules
)
```

Here `attributionIDs` selects the IDs of [retained regions](../2026-11-29-region-selection/02-retain-deselected-regions.md#give-the-two-uses-of-a-region-separate-rules), including former primary choices. WhereCore supplies versioned [matching rules and boundaries](https://github.com/kyleve/Stuff/blob/782de29bc318a487dfcc1389eacd036c27bc23b8/Plans/2026-12-25-where-derived-presence/03-gps-region-attribution.md#1-define-the-lookup-and-its-inputs) that put those IDs in canonical order. Adding a region with overlapping boundaries can change the winner. The picker’s display order has no bearing on the answer. Apply [Where’s initial defaults](04-where.md#when-france-stops-being-primary) only when the account has no saved regions. An empty primary list alone cannot establish that.

Start with France and Italy on the primary list. Follow both queries as the traveler makes these edits.

| Action | Is France primary? | Effect on GPS attribution |
| --- | --- | --- |
| Change Italy’s color | Yes | None |
| Select Spain for the first time | Yes | New set of IDs. Recheck the match. |
| Make France non-primary | **No** | None. France still counts. |
| Make France primary again | **Yes** | None. France still counts. |

**Only declared reads.** A derivation can read data only through its declared queries. CloudSyncKit evaluates them against one snapshot and passes immutable results to the calculation. It owns validation and writing the declared output. A helper cannot fetch more data through a captured store or [`SyncContext.current`](#which-context-does-a-model-method-use). Try such a helper during refinement and require a diagnostic or rejection before it can use any undeclared input. The Swift spelling and enforcement mechanism are open.

Declare any other parameters that affect the answer, such as the reporting zone, evaluation instant and version of the matching rules. Recheck the affected results when these change, even without a store edit.

### Which changes matter?

Build the dependency graph from declared relationship paths, filters, ordering and selected values. WhereCore chooses what each calculation needs. CloudSyncKit can then check the graph before opening the store and narrow each committed change to the affected accounts, ranges and output keys. A second list of triggers could drift from the query.

- **At model review**, show the path from an input to its consumers. Reject cycles through calculated outputs, even if one branch is conditional. For example, if Daily Presence uses GPS attribution, making attribution depend on Daily Presence should report both steps of that loop. Ordinary references between models can still point both ways.
- **At commit**, compare membership and relevant values before and after the complete change. Include a first match in an empty range, a last removal and changes to [availability](#observe-a-result-across-types). Combine repeated effects on the same key. An edit that affects neither selected values nor availability should cause no result update or rebuild.
- **When diagnosing a refresh**, use the same graph to explain which path matched and how many outputs it affected. A single change to the tracked set might affect years of points. A graph of types alone cannot show that cost.

### Can one query supply the IDs for another?

The [GPS sketch](WhereModel.swift#L382-L396) fetches a day’s samples, then uses their IDs to find corrections. A correction written in July can change a June point. Try expressing that relationship directly in [Q-09](README.md#q-09).

```swift
let history = account.follow(\.gpsRecording)
let samples = history.members(\.samples)
    .filter(\.timestamp, in: interval.start ..< interval.end)
let corrections = history.members(\.corrections)
    .filter(\.sampleID, in: samples.ids())
let dayInput = Query.combine(samples, corrections)
let input = try await context.read(dayInput)
```

The two paths are visible before the query runs. Only the IDs vary. If [the correction arrives first](../../Apple/Apps/Where/WhereCore/Tests/LocationHistoryReaderTests.swift#L68-L93), the day stays empty until the sample arrives. The first complete result after that includes both the point and its correction. If the sample arrives first, adding its correction must refresh that day. An unrelated July sample leaves the June selection alone.

**The filter alone cannot certify a report.** [Today’s lookup](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1442-L1475) skips correction validation for an empty set of visible samples. Otherwise it checks the entire generation before filtering. A conflicting copy of a June correction could refer to a July sample. The [report query must account for that check](https://github.com/kyleve/Stuff/blob/782de29bc318a487dfcc1389eacd036c27bc23b8/Plans/2026-12-25-where-derived-presence/01-daily-presence.md#what-must-be-true-before-reuse) even when its raw inputs stay the same. Compare an empty window with one containing a visible point. Only the second must surface the conflict. Try reusing verified evidence of integrity to avoid a full scan per read.

A [later fix can change an earlier flight](https://github.com/kyleve/Stuff/blob/3ae01dbab1d501bd032d7c73fee9fade2ad9d50b/Plans/2026-12-25-where-visit-flight-evidence/02-visit-presence.md#how-far-back-to-read). WhereCore must declare that wider scope for flight analysis. CloudSyncKit cannot infer it from the one-day filter.

## One save, two stays

The current [preview](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift) can move a unique neighboring stay that shares an exact endpoint. Suppose the traveler confirms moving the shared travel day from March 10 to March 12. The table shows the proposed visibility. Read each pair as **first stay’s departure / next stay’s arrival**, in March.

| Action | Sheet | Parent editor | Calendar and other committed readers |
| --- | --- | --- | --- |
| Open both editors | 10 / 10 | 10 / 10 | 10 / 10 |
| Preview the linked move | **12 / 12 proposed** | 10 / 10 | 10 / 10 |
| Confirm and accept the sheet | Closed | **12 / 12** | 10 / 10 |
| From there, roll back the sheet commit | Closed | **10 / 10** | 10 / 10 |
| Or cancel the parent | Closed | Closed | 10 / 10 |
| Or save the parent with the sheet commit | Closed | Closed | **12 / 12** |

**The preview shows the proposed effect.** In an interactive form the traveler has entered a departure of 12. The neighbor’s arrival is still 10 until [confirmation succeeds](#what-if-the-prompt-is-out-of-date). The [one-shot helper](WhereModel.swift#L288-L315) instead takes 12 as an argument and applies the pair in a disposable child after confirmation.

The last three rows are alternatives. Here the sheet sees its parent’s [staged changes](#when-does-the-editor-see-spain) plus its own edits. Accepting the sheet gives the parent **one identifiable commit** containing both dates. While it is the newest step, the parent can undo it as a unit and keep earlier edits. Canceling the parent discards the entire pending tree. Only the outer save commits to the root. Recheck the confirmed preview first. A newly linked neighbor needs fresh confirmation.

## What the commit tree preserves

Compare two runs of the same editor after the traveler accepts the sheet. Both now show Spain and March 12. The green box groups the changes that Undo removes together, including both dates in the nested [move action](#declaring-a-linked-move). On the left the parent chose Spain before opening the sheet, so Spain survives. On the right the sheet chose Spain, so Undo removes it too.

![Both drafts show Spain and March 12. Rolling back the sheet restores both dates to March 10, leaving Spain when the editor changed the region and France when the sheet changed it.](illustrations/commit-tree.svg)

A `Commit` has a stable identity, an author and the original edit information. Keep the specific values needed to check the change. For example, a departure edit needs the unchanged arrival the author used to validate that stay. This does not require recording everything the editor read.

A commit is a first-class value that can contain direct changes and child commits, recursively. The parent keeps each accepted subtree intact. The outer commit encloses the surviving children and its own changes. Wrapping a child never makes its edits newer.

A read can apply that tree to the editor’s baseline to produce a temporary flat snapshot. The reverse is impossible in the example above. Keep the structure for rollback, conflict resolution and sync. Preserve the order of overlapping changes. For example, if the editor adjusts the same field before and after accepting a sheet, two unordered lists of edits and children cannot tell us which value should appear.

The tree tells us what rolls back together. [The order in which the parent accepted the commits](#rolling-back-a-child) determines which one can be undone next.

After the outer save, keep its tree intact even when a later edit replaces one field or the sender combines uploads. One unchanged stay in a [large import](#one-stay-still-uses-the-import) can keep its original dates and authors without keeping the entire tree forever. [Retire the tree together](03-transport.md#retire-a-whole-commit-tree) once a verified, published replacement preserves the surviving effects and readers can switch safely.

## Check access before editing

The trip through March 10 is still on disk. [Where hides it](04-where.md#use-the-existing-launch-gate) until the tablet can safely open that history. Consumers own the lock screen and Retry action. CloudSyncKit reports the decision and enforces it even if the consumer misses an update.

In [WhereDatabase.swift](WhereDatabase.swift), Where’s process gate first verifies which account may prepare a store. This permission covers a single session. It lets CloudSyncKit check for an upgrade while the app still hides the trip. It cannot open an editor.

Construct a `SyncStore` for that account and session with the schema, configuration, upgrade policy and new-history policy. Construction checks registration. Install the optional [discard callback](#notify-the-app-about-discarded-saves) before recovery starts. It can report unpublished saves lost on confirmed expiry. A temporary outage leaves the queue intact.

The first `try await store.open()` starts preparation. Concurrent callers share that work. Each successful call returns the root context for the current verified copy. Cancel one waiter during migration. Only that call should end. The other must receive the verified root or the actual opening error. Retiring the store ends both waits and invalidates any late result.

Pass a revocable permission for this exact preparation into the store. The same account can return after a switch, so its ID cannot identify the session. Check permission when dispatching a request, installing a copy and committing a write. Delay both `open()` and `respond(to:with:)` across A → B → A. If revocation wins, no new request or installation can proceed. If a request already reached the service, [verify its outcome in the new session](03-transport.md#authorize-a-data-version-upgrade) before relying on it.

Where can then grant access to that root. The **grant** identifies the account and session. The **opening** identifies this particular store instance. The **generation** identifies the history in that store, which Reset or Replace can change. Switching from A to B and back may recover the same generation of A. That never revives the original grant or opening.

Check the original grant and current root after each wait and before using a result. Treat `store.access` as a notification. A queued `.ready` from an old opening must never authorize a read. [Where’s launch example](04-where.md#use-the-existing-launch-gate) follows a region lookup through a change of account.

The launch gate can observe `store.access` independently. Deliver the current decision and subsequent changes without a gap. This excerpt leaves out account and compatibility failures, which still take precedence.

```swift
enum StoreAccess {
    case checking
    case upgradeRequired(UpgradeRequest)
    case waitingForAnotherDevice
    case migrating
    case needsVerification
    case resyncRequired
    case ready
}

for await access in store.access {
    // The launch coordinator combines this with the app's other access checks.
    launch.update(access)
}
```

Start in `.checking`. Keep the call suspended while downloading, verifying or migrating. A required migration must finish validation and local installation before `open()` succeeds. An interruption, failure or required user decision returns a typed `StoreOpenError` to every waiting caller, without exposing the root. The gate can retry `open()` on the same handle after recovery or a [decision](#who-authorizes-an-upgrade). A stored Wait keeps access closed. A shared upgrade completed by a different device still requires local verification and conversion.

Only `.ready` permits consumers to read, observe or edit history. After loading the initial commits privately, [check again for new saves](03-transport.md#when-to-stop-catching-up). Before the first `.ready`, install a verified copy covering everything published through that second check and require the other access checks to pass. If the initial download or required catch-up is interrupted, report `.needsVerification` and support Retry. An unfinished optional pass can continue in the background without exposing partial results.

Creating a synced history [requires a connection](03-transport.md#establish-an-empty-history). If the first phone starts offline, report `.needsVerification`. On Retry, join an existing history or [create one with its complete Account tree](03-transport.md#publish-the-first-account-tree) in a single atomic commit. Keep the user context closed during initialization. Verify the complete tree and perform the required catch-up before `.ready`. Local-only stores skip the online step.

For a returning synced store, first check that the app’s declared data version matches the version verified for this copy. A [recent v6 receipt](../../Apple/Apps/Where/WhereCore/Sources/Compatibility/DataCompatibilityReceipt.swift#L73-L76) cannot admit an app that requires v7. With matching versions, use [time since the last successful sync](03-transport.md#when-can-a-device-edit-offline) to decide whether it needs to check in. A local save cannot refresh `lastSuccessfulSyncAt`. A failed check-in leaves the previous timestamp in force.

If the check is due and cannot complete, report `.needsVerification` with the queue intact. Retry can restore access to the same copy.

A verified check-in can leave the store `.ready` with uploads pending if all other access checks pass. Interrupt the local write that records the check-in. On restart, require the old timestamp and prior state or the new timestamp with the complete reconciled state. The unpublished save must remain queued with its original identity in both cases.

Another device can cross the commit limit and trigger compaction just after this tablet synced. Confirmed expiry takes precedence over a recent timestamp. Keep `.resyncRequired` until [replacement](#replace-an-expired-copy) succeeds, even across restart. Delay an old successful response until after withdrawal and verify it cannot reopen access.

Bind root and child contexts to the admitted copy. Recheck on resume and enforce access through the actual save, including for transactions started before withdrawal. Pause a sheet save and a root save, withdraw access, then let both finish. Neither may succeed against the old copy, publish a change or enqueue an upload. After recovery a fresh context can save. The old one stays invalid.

### Discarding an account’s local copy

An ordinary lock preserves the store. A [confirmed sign-out or switch](03-transport.md#when-the-icloud-account-changes) ends that account’s local session and discards the copy, including pending commits, staged imports, sync state and access receipts. Cleanup is local. It creates no domain deletions or shared history reset.

Revoke access before cleanup. Test a crash between withdrawal and removal, including failure to update an extension’s receipt. Keep the old files inaccessible and finish cleanup before reuse. Target the retired copy specifically. A delayed cleanup must never remove a new copy, even for the same account. Never reuse a writer sequence after losing its counter.

On A → B → A, require [first sync](03-transport.md#verify-the-first-download) and fresh contexts for each newly opened account. Hold a sheet and its parent open across both switches. Neither may save into the new session, even with identical account, history and object IDs.

Also carry an old [snapshot and editable copy](#when-does-the-editor-see-spain) across the switch. Submit each edit through a **fresh** editor or root. The original grant, opening and generation travel with the starting revision. Reject both submissions even if every field still matches. Check that neither stages work, changes a root value or queues an upload. Repeat after Replace.

### Who authorizes an upgrade?

WhereCore supplies the policy for raising an existing history’s minimum data version. Only an eligible recorder can upgrade automatically. [Where checks](../../Apple/Apps/Where/WhereUI/Sources/Model/WhereModel.swift#L96-L104) that recording is enabled for this installation and it has Always location permission. GPS stays stopped while the app is locked. An explicit [Wait choice](04-where.md#when-the-tablet-becomes-eligible-to-record) takes precedence.

Any authorized device that supports the new version can upgrade with the traveler’s explicit confirmation. Where presents [the warning and confirmation](04-where.md#when-can-a-tablet-upgrade-an-existing-history). Recording consent is independent.

CloudSyncKit checks the current history, requests the policy decision and [enforces it through publication](03-transport.md#authorize-a-data-version-upgrade). On first sync, finish private verification and catch-up before offering confirmation. Keep the user context closed until all access checks pass. Where supplies the recording status and checks location permission when evaluating its policy. CloudSyncKit needs no GPS types. Confirmation cannot grant an unauthorized device access.

If the traveler [chooses to wait](04-where.md#waiting-for-another-device) on a v7 tablet while the shared history still requires v6, keep the user context closed. Allow private downloads, verification and a later upgrade request. Keep pending edits queued while the versions differ. A successful check that still finds v6 cannot make the tablet ready. Once this installation verifies v7, apply the ordinary access checks again. The traveler need not confirm an upgrade that already happened.

CloudSyncKit remembers Wait locally for this installation, account, history, generation and pending upgrade. Save it before acknowledging the choice so a background restart cannot turn restored location permission into an automatic upgrade. Check it [before dispatch](03-transport.md#authorize-a-data-version-upgrade), including on Retry. It has no effect on another device or account. Simply lacking permission does not record a choice. A [confirmed sign-out or switch](#discarding-an-accounts-local-copy) clears this local Wait choice. [Test requiring explicit confirmation on rejoining](04-where.md#switching-icloud-accounts) so the pending upgrade still waits for fresh authorization. [Resuming recording on return](04-where.md#should-recording-preferences-sync) requires a fresh admission and cannot authorize that upgrade.

A fresh explicit confirmation can authorize that upgrade even while Wait applies. A failed attempt cannot silently enable automatic retries. Once the tablet verifies that the shared version has advanced past the old requirement, the choice has served its purpose. Reevaluate access against the verified version.

## Who owns a stay?

WhereCore starts with an ordinary `Account` model in the authorized history. Once [the verified copy is admitted](04-where.md#use-the-existing-launch-gate), WhereCore can use `try await context.fetch(Account.self, id: .primary)` to decide which setup steps to show. WhereCore defines that well-known ID. A fetch never creates the account. CloudSyncKit needs no `@SyncRoot` or special singleton lookup.

Illustrative Where tree after setup, with trips, a device and a region already added. Each branch holds persisted objects, even when a collection has no members.

```text
Account (.primary)
├── PlannedStays
│   ├── PlannedStay A
│   └── PlannedStay B
├── SyncedSettings
├── Devices
│   └── Device
│       └── Settings
├── GPSRecording
└── Regions
    └── RegionSettings
```

**Initial contents.** While CloudSyncKit prepares a private proposal for a new history, WhereCore supplies the `Account` with ID `.primary` and its required children. In the example above those are `PlannedStays`, `SyncedSettings`, `Devices`, `GPSRecording` and `Regions`. Start the collections empty. Trips, device registrations and region selections come later. The [approved import](04-where.md#start-one-history-from-one-verified-export) supplies its own complete tree instead.

Try having CloudSyncKit run that declaration in a private context restricted to initialization. Validate the whole tree as one outer commit. [Publish it atomically](03-transport.md#publish-the-first-account-tree) with the proposed history ID and minimum data version. This work needs no [recording consent or location permission](04-where.md#can-a-device-initialize-without-recording). It cannot register a recorder or change the required data version of an established history. If another device wins, drop the private draft and load the accepted identities and revisions. Never send the losing defaults through the ordinary export queue.

Suppose two offline devices each add a stay. Both additions must survive without either device rewriting a shared list. In [WhereModel.swift](WhereModel.swift), `PlannedStays.add` inserts a member with its own identity. Adding a stay leaves both the collection’s revision and the account’s revision unchanged.

Each owner controls creation of its children. The [creation sketch](WhereDatabase.swift#L27-L42) tries a generated `Account.New` input for the whole initial tree. A later fetch of [Account](WhereModel.swift#L22-L38) gives [typed references](#follow-a-relationship-without-loading-its-members). Looking up a stay never requires the account’s GPS history.

For GPS, try replacing the two reads in [the initial sketch](WhereModel.swift#L382-L396) with [queries composed by sample ID](#can-one-query-supply-the-ids-for-another). Read the samples and corrections together in a single snapshot, even with years of history.

These are raw inputs. [LocationHistoryReader](../../Apple/Apps/Where/WhereCore/Sources/Devices/LocationHistoryReader.swift#L29-L68) still applies device cutoffs, attribution and correction precedence. Read the corresponding removal and region policies in that same snapshot. Exercise a correction delivered before its sample, a sample exactly at midnight on March 11 and a correction arriving between the two queries. The next snapshot should reveal the change without loading every year.

| Declaration | Behavior to check |
| --- | --- |
| Required owned child | Create it with its parent. Derive its identity from the parent ID and stable relationship ID. Each device has its own settings. Renaming the Swift property cannot change that identity. |
| Optional owned child | Create and remove it explicitly. A missing download cannot count as removal. |
| Owned collection members | Give each stay its own identity and revision. Removing the last stay leaves the persisted `PlannedStays` container intact. |
| Reference to another owner’s object | Declare what happens if the target is deleted. Deleting a stay cannot delete a region it references. |

Try storing the owner ID on each member. Query membership through the context. Observers must still see the new members. Test [explicit deletion of an owner](#what-did-the-traveler-delete) separately.

In the [GPS example](WhereModel.swift), `@Owned(.appendOnly)` allows inserts and reads through the same `Members` API. A sample and a [correction](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/SampleAttributionRevision.swift) have separate identities. Retry an identical insertion and require no change. Reject a different value under the same ID, even through an editable copy or import. Resetting a correction adds a new revision. Where computes the effective attribution when the sample and corrections are available. This rule concerns ordinary edits within a history. Physical retention and account erasure have separate rules. [Converting older GPS data](04-where.md#what-if-two-samples-have-one-id) must preserve ambiguous samples or stop before publication.

### How long does a saved region live?

A traveler makes France non-primary. The phone has no visits to France yet, but a tablet has a point in Paris awaiting upload. If the phone deleted the saved region, that point could show up as Other when the tablet reconnects.

**A saved region lives with its account tree.** Its `RegionSettings` identity stays the same throughout this history. [The sketch](WhereModel.swift#L405-L418) already separates two relationships. `Regions.settings` owns the saved record. A link in `Regions.primary` says whether the region is primary. A second flag could disagree with that link.

| Operation | Effect |
| --- | --- |
| Make France non-primary | Drop only its primary link. Keep its settings and [GPS attribution](#one-query-for-three-uses). |
| Change France’s color, then make it primary again | Restore the link to the same record with its new color. |
| Delete the settings or detach them from their owner | Reject the change. No region tombstone or partial save. |

`Regions` is itself a required child with a stable identity. A caller cannot replace it to empty the collection. Reset or Replace retires the old tree. A late change cannot cross into the new generation.

This rule governs deletion within a history. [Signing out](#discarding-an-accounts-local-copy) discards this installation’s copy without deleting the shared tree. A first selection that never reached another device or the service can still be lost on sign-out or [confirmed expiry](#replace-an-expired-copy).

### Can the compiler prevent a direct delete?

[Q-09](README.md#q-09) leaves the declaration open. A stay can be deleted directly. Region settings stay editable but cannot be deleted independently. A GPS sample also forbids edits. These are different permissions even though all three records have owners.

```swift
try await context.delete(stay)            // Should compile.
try await context.delete(franceSettings)  // Should fail to compile.
```

Compare two approaches. The names are illustrative.

- **On the relationship.** A declaration such as `@Owned(memberRemoval: .withOwnerOnly)` can protect one collection while another permits removal of the same type. For that mixed case a bare value cannot identify the permission. Try exposing removal through the permitted collection and verify the member belongs to it.
- **On the type.** A protocol such as `DeletableWithOwnerOnly` can state a guarantee for every instance. Try making `delete` require a positive capability such as `IndependentlyDeletable`. A generic helper must also prove that capability.

Also try combining the two without repeating the rule. A type can forbid independent deletion everywhere. An owner could restrict deletion further but could never relax that guarantee. If permission varies by owner, leave out the bare `delete` for that type. The compiler needs to see the permission in the collection’s type. Two identical `Members<Note>` values would not give it that information.

Suppose a trip lets you delete individual notes and an account retains notes of the same type for its lifetime. Compare [the Swift type checks](README.md#q-09) with these proposed calls.

| Call for the same `Note` type | Expected result |
| --- | --- |
| `delete(note)` or a helper accepting any model | Reject at compile time. The type alone cannot establish permission. |
| `delete(note, from: account.notes)` | Reject at compile time. These notes live with the account. |
| `delete(note, from: trip.notes)` | Allow the call. Reject the edit if the note belongs to the account or a different trip. |

Check the effective rule at commit and import too. Try a bulk edit that deletes France’s settings and adds Spain. The count is unchanged, yet the whole edit must fail.

A reference’s `onDelete` describes what happens if its target goes away. It grants no permission to delete that target. Only an allowed deletion can enter [conflict resolution](#what-did-the-traveler-delete). Check [older writers](04-where.md#when-to-freeze-the-model) before accepting their deletes.

### How many members can a relationship have?

[Q-13](README.md#q-13) puts size validation on the relationship so every editor uses the same rule. For a **to-one** relationship, the Swift type already describes the range. [`Device.settings`](WhereModel.swift#L352-L364) requires exactly one child. [`RegionSettings.appearance`](WhereModel.swift#L414-L423) permits zero or one. Reject a local save that leaves a device without settings. If the settings are still downloading, [keep the import pending](#observe-a-result-across-types). A true one-to-one relationship also needs a unique owner for each child.

For **to-many** relationships, [Where’s picker](../../Apple/Apps/Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift#L11-L14) already limits local picks to five. Its [test with seven merged picks](../../Apple/Apps/Where/WhereUI/Tests/PrimaryRegionSelectionModelTests.swift#L337-L375) keeps all seven. The picker can disable an individual addition while full. CloudSyncKit must also allow a single save that swaps one member for another, even above the cap.

For illustration, give the [favorites list](#which-changes-compete) a local range of one to three. This example leaves Where’s actual limits unchanged.

```swift
@Relationship(
    count: .local(1...3, onFailure: .reject),
    onDelete: .removeLink,
    compatibility: .requiresVersion(1)
)
let favorites: Members<RegionSettings>
```

In the first release, `.local` is the only built-in count policy for `@Relationship` and `@Owned` collections. Permit either bound on its own. Omit the option for zero or more members. Check the range when declaring the model and record the bounds and their enforcement in the [versioned schema](#describe-the-sync-model).

Count distinct live member IDs in the complete relationship, including pending changes in the receiving context. A duplicate insertion uses no additional slot. A filtered screen or a partial download cannot establish the count.

**Maximum.** Check the final membership of a [local save](#when-to-validate). Reject an increase that would end above three, including a batch that jumps from two to four. With four favorites after sync, allow replacing France with Spain in either edit order, removing a member or renaming the list. Reject a fifth. For a move, check both owners. Deleting an owner ends its count requirement.

**Minimum.** Create the list with at least one favorite. Refuse a local save that removes the last one. If two devices each kept one but together removed both, show an empty, editable list. Apply the same reasoning to a minimum of two. After a merge leaves zero, allow adding one at a time. At one, allow a swap or rename and block a further decrease.

Start each example with France and Italy. The phone and tablet each save one change before seeing the other.

| Offline edits | After sync | Next local save |
| --- | --- | --- |
| One adds Ontario, the other adds Québec | Four favorites | Allow a swap or removal. Reject a fifth. |
| Each removes a different favorite | Empty and editable | Allow a new favorite. |
| Both add Ontario | Three favorites | Ontario occupies one slot. Reject a fourth. |

[Replay both delivery orders](03-transport.md#replay-a-list-on-two-devices) without trimming the list, reviving a removed link or deleting the owner.

**What if a count must hold after sync?** Put the rule on the owner with an explicit [validator and failure policy](#when-a-failure-policy-runs). If the evidence is complete and no valid merge exists, preserve both edits and show the [pending or unavailable result](#observe-a-result-across-types). Never choose a survivor by delivery order.

If only an action needs a minimum, validate that action. For example, comparing regions requires two selections. The list itself can stay empty and editable.

## Which changes compete?

**By default, choose one authored version of the object and merge to-many membership separately.** A plain `@SyncedModel` gives an ordinary mutable object one conflict group. After removing superseded versions, `.latestEdit` selects the remaining version with the latest original edit time and a [stable tie-break](README.md#q-02). This keeps together values the author saw together. Opt into fields and groups with `@SyncedModel(.mergeable)` when a combination would better reflect the edits.

Imagine a favorites list with two fields, title and color, and a to-many relationship that references regions. Both devices open **Trips** in blue with France and Italy. The phone renames it **Summer** and removes France at 09:00 UTC. The offline tablet changes blue to gold and adds Ontario at 10:00 UTC.

| Same two saves | Title | Color | Members |
| --- | --- | --- | --- |
| Whole object by default | **Trips** | Gold | Italy, Ontario |
| Independent title and color by request | **Summer** | Gold | Italy, Ontario |

The tablet wins the whole value in the first row, including the title it saw. Applying just its color change over the phone’s title would silently give the second row. Keep recording only net edits and explicit decisions. Preserve enough of the authored version to recover unchanged values with their original authors and revisions. A no-op, retry or later outer save cannot give those values a new edit time.

**If the tablet only adds Ontario, Summer wins in both rows.** Editing the collection’s membership gives the tablet no new claim on the title. Removing France from favorites leaves the region itself intact. For [planned stays](README.md#what-should-survive-a-save), WhereCore explicitly opts into field merging so Spain survives a concurrent departure change.

For each declared to-many relationship, track additions and removals by owner, relationship and member ID within the same history. Two additions of the same ID produce one membership. Omitting a member from a stale or partial list cannot remove it. [Deleting an owned object](#what-did-the-traveler-delete) follows its own rules.

Use that rule for [first region choices](04-where.md#when-two-devices-choose-regions). An explicit pick adds a membership to the shared `Regions` collection. Picking Ontario on one device and Québec on the other leaves both selected. Skipping the picker writes no membership change. Defaults shown in the form carry no authority to remove another choice.

The member’s model governs edits to its contents. WhereCore still defines the display order. A value such as a [manual day’s set of regions](../../Apple/Apps/Where/WhereCore/Sources/Days/DayPresence.swift#L12-L19) gets no relationship behavior from its Swift type alone. [Replacing a complete selection](../../Apple/Shared/CloudSyncKit/ROADMAP.md#when-should-one-selection-replace-another) remains a possible override.

### Does France stay a favorite?

**Use last write wins for concurrent edits to the same link.** First exclude edits superseded by a choice that was based on them. Among the remaining edits, [`.latestEdit`](#one-policy-interface) chooses the latest original UTC edit time. The greater original commit ID breaks a tie. A retry carries the same edit identity and time. Removing a favorite leaves the region intact.

Start each example without France. The phone adds France to favorites at 08:00 UTC and removes it in a separate save at 09:00. The phone has seen no tablet edits.

| What else reaches the reader | Is France a favorite? |
| --- | --- |
| The phone’s original addition arrives again. | **No.** The removal superseded that addition. |
| The offline tablet independently added France at 08:30. | **No.** The 09:00 removal wins. |
| The offline tablet independently added France at 09:30. | **Yes.** The 09:30 addition wins. |
| The tablet saw the removal, then reselected France with its clock back at 08:30. | **Yes.** The new choice supersedes the removal. |

## Proposed context API

The store owns infrastructure and exposes a root context. Root reads see committed values. Offer short transactions for actions and child contexts for longer work. An editor can observe changes staged in it. Existing [WhereStore](../../Apple/Apps/Where/WhereCore/Sources/Persistence/WhereStore.swift#L62-L68) nested `perform` calls share one transaction and cannot provide an independently cancelable sheet.

### What can a display change?

Where’s [stay button](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlannedStaysView.swift#L177-L199) opens an editor. The calendar should keep showing the saved trip. A summary inside the editor should show Spain as soon as the traveler picks it, even before Save. Both can use the same [planning query](WhereModel.swift#L206-L214).

**Let a `ReadContext` open an independent `EditContext`.** The reader can read, observe and capture a snapshot. Opening an editor changes nothing in the source. The editor adds writable [live instances](#what-should-a-swiftui-control-bind-to), submission, Reset, Undo and Save.

| In WhereCore | What a fresh read sees | Where a new editor saves |
| --- | --- | --- |
| `root.reader` | Committed values and their availability | To that root, after validation |
| `editor.reader` | The last valid view of this editor, including valid unsaved input | One reversible child commit in that editor |

A general reader gives its caller a way to write. Keep it in [WhereCore](../../Apple/Apps/Where/AGENTS.md#layering). The [coordinator](WhereModel.swift#L217-L251) exposes the Edit action through the injected services. Give a passive summary only [`PlanningReader`](WhereModel.swift#L192-L215) or immutable rows. The wrapper exposes the planning result and its updates. Only code in its file can reach the underlying context.

A [summary with Reset](04-where.md#two-forms-for-the-same-stay) is an editing control. Give it the same `TripEditor` as the picker. That editor can also open a sheet directly, including [to replace a pending move](WhereModel.swift#L289-L315).

```swift
let trips = services.plannedStays
let calendar = trips.planning            // Uses root.reader
let trip = try trips.editTrip(stayID: stayID)
let preview = trip.planning              // Uses editor.reader

let saved = calendar.observePlanning()
let proposed = preview.observePlanning()
```

### When does the reader advance?

**Advance on a valid edit, before Save.** Try keeping one valid revision for the editor’s readers. Start with the editor’s valid opening view. After each change, including Reset, validate the affected fields and rules together in one candidate view. Check both participants in a [linked move](04-where.md#two-forms-for-the-same-stay), even if each stay would be valid in isolation. While a check is outstanding, keep the previous view marked pending. Ignore a late check for superseded input. Advancing the reader neither accepts a proposal nor creates a commit. Save still [rechecks the receiving state](#when-to-validate).

If the traveler types March 16–15, the controls keep both dates and a direct [editor query](#which-errors-can-a-read-throw) can identify the invalid stay. The [summary](04-where.md#which-trip-does-a-summary-show) keeps Spain 10–15. Report the pause using [`QueryResult`](#observe-a-result-across-types), for example `.pending(previous: plan, reason: .incompleteEdit)`. The form explains the error. A current forecast cannot use the old dates through `requireCurrent()`. On correction publish the whole valid view together. Clear the pause even if the dates return to 10–15.

Keep the revision on the editor, including when nobody is observing. A new reader, a count and a first lookup of Home during the pause must agree with the existing summary. Caching each subscriber’s last result could mix dates from one revision with settings from another. The cost is that even an unrelated correction in this editor can wait. Other editors and the calendar keep their own views.

Use `.unavailable` without a safe prior result. Keep incomplete input distinct from missing sync data and storage failures. Fixing the dates cannot clear a missing dependency. A deletion accepted by this source or loss of access takes precedence over a held preview. A [snapshot](#when-does-a-snapshot-advance) keeps the values and availability it captured while authorized. A [temporary read scope](#which-context-does-a-model-method-use) expires with the call. Neither can open an editor.

### Where does a new editor save?

In [Q-09](README.md#q-09), try opening the editor from the same reader that supplied the display. Inside WhereCore the two levels look alike.

```swift
let editor = try root.reader.edit()      // The calendar’s Edit button
let sheet = try editor.reader.edit()     // A sheet inside that editor
```

A reader can advance between displaying a row and tapping Edit. Capture the authorized revision when opening. Show the values actually opened before accepting new input. If the stay has disappeared, report it. A [standalone edit](WhereModel.swift#L236-L245) based on an earlier display still needs that snapshot’s original revisions.

Keep each new editor tied to its source and starting revision. Check access at opening and again on Save. On cancellation discard only that editor’s work. A sheet saves [one atomic, undoable commit](#rolling-back-a-child) into its parent. The calendar changes only on an outer save. Close subscriptions and reject late work if the source closes or the opening changes. Never redirect a sheet to the root or a replacement account.

**A sheet can start from valid, unsubmitted input.** If the parent shows Spain, the sheet opens on Spain without forcing the parent to stage it. The child starts with no edits of its own. Opening and immediately saving it must leave the parent’s proposal intact and add no commit. For a [paused preview](#when-does-the-reader-advance), try disabling Edit until the form is valid again.

Keep the displayed values separate from the parent’s accepted values and revisions. Apply only the sheet’s edits to the accepted work and validate the result. Record only [the edits and evidence](#what-travels-with-an-edit) from that check. After a date-only save, [Reset in the parent](04-where.md#which-trip-does-a-summary-show) can still discard Spain and keep the new dates.

Today [Where compares the entire original stay](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift#L72-L81) and [writes whole stays](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift#L66-L83). Passing the displayed stay straight through could reject an independent edit or save an unsubmitted destination.

For example, the parent privately moves departure from March 10 to 12. A sheet looking for neighbors on the 12th might miss a stay still arriving on the 10th. If the [participants or the move](04-where.md#when-a-neighbor-arrives-after-opening) differ on the accepted dates, stop for fresh review.

### When does the editor see Spain?

**Look at what the caller fetched.** With [a live observable](#what-should-a-swiftui-control-bind-to), every screen bound to that instance sees Spain as soon as someone types it. That input is private to the context. A screen that needs to cancel independently should have its own child.

An `Editable<PlannedStay>` is a detached value. Editing or discarding one copy leaves every other copy alone. In the examples below, the editor sees a new destination only after the caller submits it.

For [a standalone change](WhereModel.swift#L230-L245), the picker opens with a `Snapshot<PlannedStay>`. It contains the immutable stay and the [revisions behind it](#what-each-revision-tells-us). Calling `stay.editable()` creates an `Editable<PlannedStay>` without another read. If another device picks Italy, looking up the stay again on confirmation could make it appear that the traveler saw Italy. A plain `PlannedStay` from a report or archive has no revision information.

**Keep the original values, their revisions, the current values and which fields the caller edited.** Copies can share the immutable starting value and store just the edited fields alongside it. An edit marks a field for comparison even when it returns to its original value. The editor can then reverse staged Spain back to France. At the outer save France already matches the saved trip, so the destination needs no write.

In the standalone sketch, `root.save(trip)` checks and commits just that proposal in one transaction and returns the resulting snapshot. A subsequent edit starts there. For [a longer edit](WhereModel.swift#L253-L280), start with `editor.editable()`. If the stay has no private input, this gives the same values and revisions as calling `editable()` on a snapshot of the accepted stay. [An unfinished stay](#what-does-the-child-read-before-save) can have inputs that no `PlannedStay` can hold.

Illustrative calls through WhereCore on separate UI events. Keep the same `TripEditor` across prompts.

```swift
let editor = try services.plannedStays.editTrip(stayID: stayID)
var trip = try await editor.editable()   // France, departing March 10
trip.region = spain
var spare = trip
spare.region = france

try editor.updateDestination(trip)    // Spain is staged.
try editor.updateDestination(spare)   // France is staged.
```

### What should a SwiftUI control bind to?

**One live instance per edit context, model type and object ID.** A picker and a summary can look up the same French stay independently. If they use the same editor, both get the same reference. Choosing Spain updates both screens immediately. Either can reset the shared input. For a separately cancelable form, open a child context before the first lookup.

This follows Core Data’s [uniquing rule](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreData/FaultingandUniquing.html) and [child saves](https://developer.apple.com/documentation/coredata/nsmanagedobjectcontext). It applies to the generated observable type. The immutable `PlannedStay` and [editable copies](#when-does-the-editor-see-spain) remain values. Retained snapshots stay at their captured revisions.

For [the stay](WhereModel.swift#L65-L81), try a generated `@MainActor` class named `PlannedStay.Live` marked `@Observable`. In this [Q-09](README.md#q-09) sketch, two controls use the same [WhereCore editor](WhereModel.swift#L247-L286).

```swift
let editor = try services.plannedStays.editTrip(stayID: stayID)
let stay = try await editor.live()
let summary = try await editor.live()
precondition(stay === summary)

@Bindable var fields = stay
let selection: Binding<Region> = $fields.region
selection.wrappedValue = spain
precondition(summary.region == spain)
```

[WhereUI](../../Apple/Apps/Where/WhereUI/AGENTS.md#observable-ownership) retains the editor for the flow. The context supplies the shared instance even if two lookups overlap or one reaches the stay through a relationship. Advancing the same editor updates that instance in place. Dismissing one screen releases its interest. Other screens keep the input. Closing the context or [losing access](#check-access-before-editing) prevents late work from updating a reopened editor, even for the same account and stay.

Use one [context observation](#observe-a-result-across-types) for the initial value and later revisions. A change during the first lookup must appear in that result or a subsequent one, possibly superseded by a newer complete view. A binding write cannot save to the parent. `stay.editableCopy()` still captures an independent value with its original revisions and proposals.

**Track the field read on this instance.** [SwiftUI tracks model property reads](https://developer.apple.com/documentation/swiftui/managing-model-data-in-your-app). A control can write a property through a [binding from `@Bindable`](https://developer.apple.com/documentation/swiftui/bindable). Try `@ObservationIgnored` on the stored `Editable<PlannedStay>` and generate [tracked accessors](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0395-observability.md#computed-properties) for each exposed field. Register a read on the field’s key path and announce a mutation only when the value changes. Reuse the editable value’s [equality and edit rules](#when-does-an-assignment-create-an-edit). Reading only the region should create no dependency on departure. A repeated Spain assignment should neither notify that reader nor replace the edit ID.

In an isolated Swift 6.4.2 check, a reader accessed only the region. Each write went through a SwiftUI binding after registering a fresh `withObservationTracking` callback. The table compares two handwritten examples using equivalent editable values. A view that also reads dates can legitimately update for both fields.

| Change to the same stay | One tracked property for the whole value | Per-field tracking |
| --- | --- | --- |
| Move departure from March 10 to 12 | 1 | **0** |
| Change France to Spain | 1 | 1 |
| Assign Spain again | 0 | 0 |

Repeat with generated code. Read the region through one lookup and change it through a second lookup in the same context. The first reader must receive the change. Change the region in another child and require zero callbacks in the first until it takes in that change. Check [the mounted controls](04-where.md#two-forms-for-the-same-stay) separately. Callback counts alone cannot establish what the traveler sees.

### How does a sheet update the parent form?

**An independent form starts a child before typing.** In this [WhereCore sketch](WhereModel.swift#L253-L286), `editor` is the trip’s `EditContext`. Keep the child for the whole sheet. Capture its starting view before typing so the [neighbor preview](04-where.md#query-a-trip-while-editing) can still find the original arrival.

```swift
let sheet = editor.edit()
let first = try await sheet.live(PlannedStay.self, id: stayID)
let second = try await sheet.live(PlannedStay.self, id: stayID)
let parent = try await editor.live(PlannedStay.self, id: stayID)

precondition(first === second)
precondition(first !== parent)
```

**Merge into the parent first.** Changing March 10 to March 12 updates both controls in the sheet. For an [interactive move](#what-if-the-prompt-is-out-of-date), [confirming the displayed proposal](04-where.md#what-can-where-show-when-a-prompt-changes) validates and pushes [one commit containing both dates](#one-save-two-stays) into the parent. There is no second Save on that sheet. The parent then updates its existing observables from the complete result.

- **Untouched departure in the parent.** Both parent screens adopt March 12 and its revision. Bypass the editing setter so the next destination change cannot accidentally propose a date change.
- **Unsubmitted March 11 in the parent.** Both parent screens keep that proposal and its original March 10 revision. Show the accepted March 12 move separately for review. [Reset](#what-does-reset-restore) reveals March 12 on both screens.
- **A sibling has its own March 11.** Its proposal belongs to that child. Recheck it against the changed parent before accepting it. Matching dates alone cannot establish that the sibling submitted anything.

Canceling or rejecting the sheet leaves the parent alone. A successful submission clears only the input it accepted. [Newer typing](04-where.md#two-forms-for-the-same-stay) can belong to the same instance. Successful [Undo](#rolling-back-a-child) updates the parent from the recomputed result. Ignore a delayed update for the undone move. The calendar waits for the outer save. Where still chooses [when an editor takes in outside changes](#advance-an-editor-with-work-in-progress).

### What does the child read before Save?

**Query the editor directly to include unfinished changes.** Open a new child called `sheet` on a stay in France. Choose Spain on its [live stay](#what-should-a-swiftui-control-bind-to). The stay immediately matches Spain and stops matching France in that editor, as with [ordinary Core Data fetches](https://developer.apple.com/documentation/coredata/nsfetchrequest/includespendingchanges). The parent, an already open sibling and a snapshot taken before the edit still see France. The [reader from this editor](#when-does-the-reader-advance) follows only valid revisions. A detached copy alone cannot change any query.

Evaluate filters, ordering, counts and pages against one [captured view](#when-does-a-snapshot-advance) that includes the editor’s current inputs. A reset can change the next answer without a commit. A read cannot stage a change or approve a move.

Keep the editor’s [accepted values](#which-fields-should-the-editor-compare) available separately. When the traveler submits Spain, compare it with the accepted France. Comparing it with the Spain already visible in the form would lose the edit.

**Can a stay match Spain while its dates are invalid?** Move an existing stay from March 10–15 to March 16–20. Each endpoint is a valid [date window](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift#L25-L58). The pair briefly fails [the stay’s ordering rule](WhereModel.swift#L96-L104). The destination is still known.

| Edit in the child | Spain filter | Arrival / departure in the form | Constructing a `PlannedStay` |
| --- | --- | --- | --- |
| Open the French stay | No match | 10 / 15 | Succeeds |
| Choose Spain | Matches | 10 / 15 | Succeeds |
| Set arrival to March 16 | Matches | **16 / 15** | **`arrivalAfterDeparture`** |
| Set departure to March 20 | Matches | 16 / 20 | Succeeds |

**Which type can hold March 16–15?** The proposed [Q-09](README.md#q-09) spelling is `Editable<PlannedStay>`. Keep each field’s declared type. Rerun the [declared date check](WhereModel.swift#L96-L104) when either endpoint changes so the form can explain the problem immediately. The editable value keeps both inputs while [Save](#when-to-validate) still requires a valid result.

For a new stay with no destination yet, there is no `Region` to put in an editable stay. Keep that choice in [WhereUI’s creation form](04-where.md#two-forms-for-the-same-stay) until the traveler picks one. Existing stays can keep a required region.

Relaxing the `PlannedStay` initializer during editing would let a reversed range escape into [forecasting](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlanningSnapshot.swift#L20-L37). That code relies on [closed ranges](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift#L93-L99) with ordered bounds. Keep that check in the initializer and [validate decoded values](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift#L81-L91) at persistence boundaries.

### Which projection should the caller request?

**Ask explicitly for an editable copy.** An ordinary read still promises a valid domain value, even in an editor. The projection says what to return for each match. Keep the filter, order, page and captured inputs the same across projections.

Illustrative [Q-09](README.md#q-09) calls. Include [a second, valid stay in Spain](04-where.md#query-a-trip-while-editing). Each read uses the same snapshot taken directly on the sheet while the edited stay’s arrival is March 16 and departure is March 15. Observe the same queries on the sheet itself to follow later edits.

```swift
let inSpain = Query(Account.self, id: .primary)
    .follow(\.plannedStays)
    .members(\.stays)
    .filter(\.region, equalTo: spain)
    .sorted(by: \.arrival.earliest, then: \.id.rawValue.uuidString)

let view = try await sheet.snapshot()
let ids = try await view.read(inSpain.ids())
let inputs = try await view.read(inSpain.editable())
let stays = try await view.read(inSpain)
```

| Projection | Current values | Single read at March 16–15 | Observer after correction to March 16–20 |
| --- | --- | --- | --- |
| `inSpain.ids()` | Stay IDs | Includes the edited stay | Same IDs. No value update needed. |
| `inSpain.editable()` | Detached `Editable<PlannedStay>` values | Includes both dates for correction | Shows March 16–20 |
| `inSpain` | Validated stays | Throws with the stay ID and `arrivalAfterDeparture` | Recovers from an error event and shows both valid stays |

Check the region directly. Only the last read needs to construct a `PlannedStay`. A forecast that needs all the matches must explain why it cannot give a current answer. Silently dropping a stay or substituting old dates would give the traveler an incorrect trip. A caller can still read [the other stay](04-where.md#query-a-trip-while-editing) on its own.

The [by-ID lookup](WhereModel.swift#L269-L273) also asks for `.editable()`. Give each copy the visible values, the proposals and their identities, and the original values and revisions, just like `stay.editableCopy()` on the live instance. [Resetting the copy](#what-does-reset-restore) returns it to France and March 10–15. The sheet still shows Spain and March 16–15.

### Which errors can a read throw?

Try [Swift typed throws](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0413-typed-throws.md) for a single read. The proposed signature is `async throws(ReadError<Issue>) -> QueryResult<Value>`, where the query determines both `Value` and `Issue`. Every read can still lose access, be cancelled or encounter a storage error.

```swift
enum ReadError<Issue: Error>: Error {
    case source(any Error)
    case invalid(Issue)
}

do {
    let result = try await view.read(inSpain)
    showStays(result)
} catch {
    switch error {
    case let .invalid(row): showProblem(for: row.id, reason: row.reason)
    case let .source(cause): throw cause
    }
}
```

For this region filter, IDs and editable copies use `ReadError<Never>`. A caller switching on that error only needs `.source`. Preserve the original error inside it, including cancellation.

The ordinary stay query uses `ReadError<InvalidRow<PlannedStay>>`. An exhaustive switch must handle `.invalid` too. The row carries the stay’s typed ID and the original validation error. A predicate that itself constructs a domain value would need to account for that failure too.

**Report the first invalid match in the requested result.** Select by filter, order and page before constructing the requested objects. For the Spain query, order by arrival and break ties by stable ID. Fail the ordinary read with the first invalid stay’s ID and cause. Do not return a partial list or let storage scan order pick the error. A form that wants [all the problems](04-where.md#query-a-trip-while-editing) can request `.editable()` and validate each copy.

For a collection without an explicit sort, try stable ID order. For example, order [matching neighbors](WhereModel.swift#L177-L186) by the same UUID string used to break calendar ties. [Q-09](README.md#q-09) still needs to decide how to handle models without a defined ID order.

Keep [availability](#observe-a-result-across-types) in `QueryResult`. For example, the calendar may still be waiting for a required part. Calling `requireCurrent()` is a separate operation that can also fail. A helper that does both, like [`TripEditor.editable()`](WhereModel.swift#L269-L273), cannot promise to throw only the projection’s error.

**What makes the error type trustworthy?** Try declaring `func validated() throws(PlannedStay.ValidationError) -> PlannedStay` on the editable copy. That conversion only constructs a value. It creates no write and cannot authorize a [linked move](#declaring-a-linked-move). Today [the stay initializer and both validation methods](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift#L53-L91) use untyped `throws`. Forwarding the error directly requires typed signatures throughout, including [both field rules and the stay check](WhereModel.swift#L65-L104) in the proposal.

Use the constructor’s declared failure. A nested `ValidationError` enum can describe only some of the errors a constructor might throw. For example, [a stored stay](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayRecord.swift#L37-L42) can fail either the stay’s own checks or a record ID check. Keep an untyped cause if a model cannot make a narrower guarantee.

Check [stays and Home together](WhereModel.swift#L206-L214) directly on the child before advancing its reader. The saved forecast still reads the root. The [Home rule](WhereModel.swift#L335-L345) and [stay rule](WhereModel.swift#L83-L88) can both report [an unsupported region](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/HomeRegionRecord.swift#L30-L36). Try a WhereCore error with `.home(reason)` and `.stay(id, reason)` so CloudSyncKit does not have to know about Where’s settings.

**Keep observing through corrections.** Throwing from [an async iterator](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0298-asyncsequence.md) ends iteration. When observing the editor directly, try delivering an invalid stay as an event carrying the same issue. A single subscriber can then see the error at March 16–15 and the corrected stays at March 16–20. The [editor’s reader](#when-does-the-reader-advance) reports a pause and resumes with the correction. Losing access still ends delivery. [Q-09](README.md#q-09) leaves the error types and observation API open.

### When does an assignment create an edit?

**Compare the new value with the field’s current value in this copy.** For an `Equatable` field, an equal assignment does nothing. An untouched field stays untouched. If the copy already proposes Spain, assigning Spain again preserves the proposal and its identity. Changing it back to France is a new edit even when France was the original destination.

The [Where sketch](WhereModel.swift) has ten `@Synced` fields. All ten support `Equatable`. For the first version, consider requiring it on ordinary editable field values. The [region](../../Apple/Apps/Where/RegionKit/Sources/Region.swift#L17-L20) compares by stable ID and a [date window](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift#L25-L32) includes both bounds. Comparing one field needs no whole-model comparison or [relationship traversal](#follow-a-relationship-without-loading-its-members).

Equality concerns the stored choice. For example, [the recording preference](WhereModel.swift#L360-L364) can be unconfirmed (`nil`) or explicitly off (`false`). Assigning `nil` to `nil` does nothing. Changing `nil` to `false` is an edit. Keep explicit actions such as [clearing a quarantined nickname](04-where.md#what-does-clearing-a-nickname-save) or [keeping the displayed dates](#when-the-traveler-keeps-the-displayed-dates) separate. Either can carry a decision even when the visible value stays the same.

### Which fields should the editor compare?

**The editable value identifies the proposed fields.** The editor skips [edits it already accepted](#how-can-the-editor-recognize-a-retry), then compares new proposals with its current staged values. Move `spare.region = france` below the first update and the result is the same. In both cases the copy changed from Spain to France and the editor accepted Spain first.

Now let a sheet move the shared day to March 12 between those updates. Both copies still show March 10. Here is what the editor sees when it receives `spare`.

| Field | In the editor | In the copy | What the editor does |
| --- | --- | --- | --- |
| Destination | Spain | France, edited | Stage France |
| Departure | March 12 | March 10, untouched | Keep March 12 |

WhereCore’s [destination update](WhereModel.swift#L275-L280) calls `editor.update(trip, allowingOnly: \.region)`. Check the entire proposal before staging anything. Reject a proposed date edit because it needs its own [neighbor preview](04-where.md#prove-one-workflow-before-moving-the-rest). An old, untouched date in a copy cannot trigger that rejection.

Keep the [order of staged changes](#what-the-commit-tree-preserves) so the sheet can still be checked against what it saw. An update creates no child commit. The calendar still sees the saved trip. Only the date move has an effect at the outer save. Without the sheet, the round trip to Spain and back produces no commit or upload.

Keep the original revisions for [conflict checks](#saving-the-trip). A tablet choosing Italy can still require review. The model’s [merge policy](#which-changes-compete) remains in force.

### Can staging refresh the caller’s copy?

**Submitting an editable value leaves every copy alone.** With Spain staged and no private input, a fresh `editor.editable()` starts at Spain. The first copy still has its original France and its proposed Spain. It can be inspected or edited again without fetching the stay.

[Broadway’s earlier setter](https://github.com/kyleve/Stuff/blob/76a45f13e48596744e4b9e444030de4cf37c3bc4/Shared/Broadway/BroadwayCore/Sources/CopyOnWrite.swift#L62-L71) let copies [share a stylesheet cache](https://github.com/kyleve/Stuff/blob/76a45f13e48596744e4b9e444030de4cf37c3bc4/Shared/Broadway/BroadwayCore/Sources/BStylesheets.swift#L51-L69). In an isolated trial, using that setter to advance a copy’s starting values left Spain staged if the copy changed before the first submission and France if it changed afterwards. Even editing and restoring an unrelated note could separate the storage and change the outcome. Keeping the comparison in the editor avoids that dependency.

### How can the editor recognize a retry?

An old copy still shows Spain after the traveler returns to France. If a binding sets Spain on that copy again, submitting it must leave France staged. The traveler can choose Spain again on a copy that shows France.

Try an opaque local ID for each field edit. The editable value keeps the latest proposal per edited field. Copies keep the same ID until the value changes. Changing a different field leaves this ID alone. An independent choice gets its own ID, even if two copies started from the same revision. A counter kept inside the value could give both choices the same number.

| In one editor, starting in France | Local destination edit | Editor after submission |
| --- | --- | --- |
| Assign France on the untouched copy | None | France |
| Choose Spain on `trip` | A | Spain |
| Set Spain again on `trip` | Still A | Spain |
| Copy `trip` and change Spain to France on the copy | B | France |
| Set Spain again on the old `trip` | Still A, already accepted | **France** |
| Fetch a copy showing France and choose Spain | C | **Spain** |

Under this proposal the editor remembers every field edit it successfully accepts until it closes. Check access and the update’s allowed fields, even on a retry. Stage any changes and remember the newly accepted IDs in one step. A rejected update consumes no IDs. A retry cannot repeat an accepted edit or suppress a new edit to another field.

**Even an accepted match matters.** Have two independent copies choose Spain. Accept both, then stage France. Retrying the second Spain must leave France intact. Forgetting its ID because the editor already showed Spain would let the retry reverse the later choice. A [query](#observe-a-result-across-types) can skip an intermediate result. Use the editor’s record of accepted edits to recognize a submission even when no value changed.

**A retry can include a new edit.** In an editor for [region appearance](WhereModel.swift#L421-L427), accept orange, then choose blue in another copy. After accepting blue, change only the symbol on the original orange copy. Submitting it should keep blue and use the new symbol. Ignoring the whole copy would lose the symbol. Reapplying the whole copy would restore orange.

Each editor tracks its own acceptances. The IDs grant no write authority, establish no ordering between writers and never travel to CloudKit. Keep [lost replies to a durable save](#saving-the-trip) separate. [Q-09](README.md#q-09) leaves the ID mechanism and the cost of remembering accepted edits open.

### What does Reset restore?

**Reset discards private edits. [Undo](#rolling-back-a-child) reverses the newest pending child commit after validation.** The source of the restored values depends on what the caller resets.

- Resetting the [live instance](#how-does-a-sheet-update-the-parent-form) reveals its context’s current accepted values and revisions on every screen sharing it. Reset never advances that context to a newer store snapshot.
- A [detached editable value](#when-does-the-editor-see-spain) restores its own starting values and revisions without reading the editor. Other copies stay independent.

Both resets clear the proposals on that shared instance or detached copy. Neither stages an edit, changes the editor’s [record of accepted edits](#how-can-the-editor-recognize-a-retry) or consumes an Undo step. The Swift names remain proposals.

The form opens with a March 10 departure. Type March 11 privately and take a detached copy with `var copy = stay.editableCopy()`. The sheet then moves the first stay’s departure and the next stay’s arrival to March 12. Try each action separately from that point.

| Action | Live departure | Detached copy | Parent’s accepted dates |
| --- | --- | --- | --- |
| Reset the form with `stay.reset()` | **March 12** | March 11 | 12 / 12 |
| Reset the copy with `copy.reset()` | March 11 | **March 10** | 12 / 12 |
| Undo the sheet with `try await editor.undo(move)` | March 11 | March 11 | **10 / 10** |

**Why does choosing France differ from resetting to France?** A developer can inspect the original destination through `spare.original.region` while the copy shows Spain.

Start each row with Spain staged, a copy showing Spain and an original destination of France. Call `editor.updateDestination(spare)` after the indicated operation.

| Operation on the copy | Copy now shows | Proposed fields | Editor then shows |
| --- | --- | --- | --- |
| `spare.reset()` | France | None | **Spain** |
| `spare.region = france` | France | Destination | **France** |

The reset copy already shows France. Assigning France again on that copy is an [equal assignment](#when-does-an-assignment-create-an-edit) and leaves Spain staged. To change the trip back to France after reset, fetch a copy showing Spain, choose France and submit it.

### Saving the trip

Return to Where’s `TripEditor` with Spain staged. The traveler accepts the shared-day move, then taps Undo before saving the trip.

```swift
var move = try await editor.moveSharedDay(to: march12, replacing: nil, confirm: showMove)

if let move {
    try await editor.undo(move)
}
try await editor.save()  // Spain, with both original March 10 endpoints
```

To keep the move, save without Undo. Canceling the parent closes the editor and discards all its pending work. Declining this one-shot move closes its disposable sheet. [Dismissing an interactive prompt](#what-if-the-prompt-is-out-of-date) keeps the sheet open. A rejection or cancellation before acceptance leaves no child commit. If an outer save needs a new preview, keep the editor and the traveler’s inputs for the next attempt while access remains valid.

The [Swift example](WhereModel.swift) proposes a `Preview<MoveSharedDay>` containing the exact action, its display values and its basis. The traveler confirms that proposal. `sheet.apply(proposal)` never takes a second date or a separately constructed action. No storage transaction spans the prompt.

At application and each enclosing save, recheck the proposed change against the receiving context’s accepted state just before the action. Include prior staged edits. Keep [private typing](04-where.md#two-forms-for-the-same-stay) out of that check. Check the participants’ relevant revisions and the choice of neighbor. While a prompt is open also check [which input the sheet proposed](#what-if-the-prompt-is-out-of-date). A [new conflict](04-where.md#prove-one-workflow-before-moving-the-rest) can leave the displayed dates unchanged. Undoing the action removes its check. A receiver validates the authored move and merged result without rerunning the preview.

A nonempty sheet returns the commit it added to the editor. A no-op returns `nil`. The proposed `expecting:` argument checks the identity of the latest pending commit. A delayed retry must never undo a different commit. Accepting or undoing the sheet changes the editor’s observable state in one step. Neither operation changes root readers or queues an upload. An editor-wide rollback discards its own work and accepted children together. Rolling back pending work cannot retract a published commit.

Use the editable value’s original values and revisions for validation and to check for intervening changes. Compare [the fields the caller edited](#which-fields-should-the-editor-compare) with the receiving context’s current state. Determine the final effect against the authorized baseline for the outer save.

Recheck the [session and history](#check-access-before-editing), object identity and revisions when accepting the work and at each save. A detached value grants no write access. Validate the [complete result](#when-to-validate) at commit. A [date edit](#when-a-hidden-arrival-can-return) can settle a known conflict without writing the untouched date. Account separately for [explicit resolutions](#when-the-traveler-keeps-the-displayed-dates).

If the only change is France to Spain and back before the outer save, there is no durable revision, root notification or upload. This holds even if the sheet first committed Spain to the parent. If the dates still change, the outer commit must carry their effects without publishing a region edit for either Spain or France. Saving Spain to the root and then saving France expresses a new choice, even if uploads can be combined.

Start a new standalone edit from the snapshot returned by `root.save`. After a trip editor saves, read the saved trip to begin another edit. Existing copies retain their starting values and revisions. A failed save keeps the inputs available while access remains valid.

If a reply is lost, the proposed `root.save` retries the same submission. Calling `changeDestination` again would start a new attempt. Drop the reply after Spain commits, then deliver a newer choice of Italy before retry. Require one Spain commit, Italy still current and no new prompt for the completed operation. A late receipt cannot replace newer typing.

If another writer extends the stay, use the current departure and its original author when applying a destination edit. The editor can refresh untouched fields without mutating a detached copy or changing what the traveler approved. If the same field changed before Save, preserve the proposed edit and recheck the preview with the traveler. Apply the same check when a child saves after its parent changed. A known account switch, history replacement or retirement invalidates stale work, including callbacks still in flight.

When disconnected writers have already saved, apply the [declared merge policies](#which-dates-should-survive). They cannot waive the preview checks for an open editor.

### What if the prompt is out of date?

**Ask again if the decision changed.** The traveler is about to move a shared day from March 10 to March 12. A second control on the same sheet changes the departure to March 13. Confirm on the first prompt can no longer move either stay. Keep the 13th in the sheet and both 10s in the parent. Otherwise the traveler could approve a change they just reconsidered.

Try two hooks for the **same preview**. CloudSyncKit owns the checks. [WhereCore](WhereModel.swift#L430-L502) turns the result into dates, stays and reasons that [WhereUI can present](04-where.md#what-can-where-show-when-a-prompt-changes).

| Hook on the child edit context | What the caller gets |
| --- | --- |
| `observe(proposal)` | The current status on subscription and changes while the prompt is visible. A late subscriber can learn the proposal already needs review. |
| `confirm(_:accepted:needsReview:)` | Two required trailing closures. The first receives the accepted child commit. The second receives the same review as an observer. Confirmation works without an observer. |

Call exactly one closure before a normal return, once the outcome is settled and the write transaction has ended. Both closures are synchronous and nonescaping. [WhereCore runs them on the main actor](WhereModel.swift#L487-L502). A thrown error calls neither. Keep the original storage, authorization or cancellation error available to the caller.

Where keeps its [interactive child](#how-does-a-sheet-update-the-parent-form) through corrections. Capture the original view for neighbor selection, the actual proposed inputs and their edit identities together. Give each presentation a new local identity. Associate it with the exact action and evidence inside that sheet. Only the latest preview request in this opening can install a proposal in the sheet or present it in the UI. An explicit request for another preview retires the previous prompt and any unused offer. Reject an obsolete completion before it can replace the active proposal. A caller cannot substitute a different day or approve a replacement by returning the old ID.

**What invalidates the prompt?** Check the originating sheet’s relevant edit identities. Reset retires the proposal. WhereUI binds the neighbor toggle directly to the sheet’s `movesNext` input so every actual change updates its identity before the setter returns.

Check the receiving parent’s accepted dates, participant identities, matching neighbors and known conflicts that affect this action. Use the same checks for observation and confirmation. Equal reassignment leaves an input intact. A different edit that returns to the same date still needs review. An unrelated color change, a sibling’s typing and the parent’s private input cannot invalidate a move by themselves. A [manual refresh](#advance-an-editor-with-work-in-progress) still controls when the editor adopts outside changes.

**Check through acceptance.** A change can land during an awaited validation. Prepare the action privately, then recheck the prompt, access, input identities and receiving state in the same atomic step that accepts the sheet into its parent. If a relevant change won the race, discard the attempted action. Keep the current form and its original view. The rejected attempt adds no staged edits, Undo step or upload. A successful attempt acknowledges only the edits it accepted. Later saves recheck the accepted action’s evidence without consulting a closed sheet.

**Include a new prompt when the choice is clear.** If the traveler changes March 12 to March 13, use the same preview builder and validation checks as an explicit request. Recheck that the request still owns the sheet and the inputs are current before issuing a fresh prompt with its own revision evidence. If March 14 arrived during those checks, discard the unfinished March 13 proposal and evaluate the current inputs. The UI can [present a checked replacement directly](04-where.md#what-can-where-show-when-a-prompt-changes). It still needs a separate confirmation and the same checks through acceptance.

Only offer a replacement when the sheet has all inputs and can construct a single valid action without deciding anything for the traveler. If the neighbor was excluded, participants need review, input is invalid, a stay was removed, the form reset or a merge is required, return the explanation alone. After correction or a manual merge the UI can ask for a new preview.

**Which view should the next preview use?** For new typing on the sheet, keep the original neighbor lookup. If the parent’s accepted work changed, offer [Show Latest Changes](#advance-an-editor-with-work-in-progress) before retry. Rebuild from the refreshed pre-action view, preserve the old comparison and the sheet’s edits, and show the revised proposal. Check that a merge choice still applies to the input and accepted revisions it compared. If either changed, preserve the newer input and refresh the comparison before applying the choice.

The [one-shot helper](WhereModel.swift#L288-L315) owns a disposable child. Its separate apply and save calls are safe only if a failed attempt cannot leave staged work behind. The interactive operation combines those steps so retrying a stale prompt cannot start on the rejected dates. An [already accepted move](#how-can-the-editor-retry-an-accepted-move) that fails at the outer save has a different recovery path.

**One outcome per prompt.** The first relevant change immediately prevents acceptance. Once the checks finish, freeze one review, including any replacement ID, for observation and Confirm. Later edits invalidate the replacement in turn. They cannot change the review already issued for the original. Check current status when observation starts and recheck on Confirm even without an observer. A late “ready” update cannot revive a prompt.

Serialize dismissal with acceptance. Dismissing the original retires its unused offer. Switching to the replacement transfers ownership without dismissing the original. A late dismissal for the old ID cannot retire the new one. If dismissal wins against Confirm, keep the sheet open. If acceptance wins, dismissal returns the same commit as Confirm. Even repeated taps add just one Undo step. Access checks still apply before returning the receipt.

This local review creates no [synced conflict or resolution](#when-nobody-responds). Keep failures distinct. Missing required data can prevent a fresh preview. Preserve storage and cancellation errors. When authorization ends, clear the presentation, end observation and reject late calls without returning trip data.

### How can the editor retry an accepted move?

Suppose the editor has Spain and an accepted move to March 12. The next stay now ends on March 21 instead of 20 because another device extended it. The outer save rejects the stale confirmation and identifies its pending sheet commit. Calling the ordinary move again on 12 / 12 would find no change. The [current neighbor rule](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift#L24-L36) needs the original 10 / 10.

Try [reopening only the newest pending child](WhereModel.swift) for review. The sheet starts on the refreshed parent just before that child. It sees Spain, 10 / 10 and the new end date. The current editor still holds the first proposal while the sheet is open.

```swift
// Alternative to Undo. Save identified the retained move, and the traveler chose Review.
if let stale = move, let replacement = try await editor.moveSharedDay(
    to: march12, replacing: stale, confirm: showMove
) {
    move = replacement
    try await editor.save()
}
```

Here `move` is the retained, mutable sheet token. On confirmation recheck its identity, the participants and the new preview. Atomically replace the child with one newly validated commit. Canceling the review or losing the race leaves the editor intact. A stale Undo cannot remove the replacement. If there is no unique neighbor, offer to undo the old move and keep Spain. If newer children exist, follow [newest-first undo](#rolling-back-a-child) before revisiting this one.

This is a [Q-09 proposal](README.md#q-09). The library has to retain the original decision scope while recomputing a preview. For a [single stay extended to March 12](04-where.md#prove-one-workflow-before-moving-the-rest), show the effect of an unseen March 10 arrival instead of silently treating it as already settled. That case needs no linked move.

### Which context does a model method use?

In both one-shot sketches the editor opens a clean sheet. The preview reads its starting view and only an accepted proposal writes. An [interactive sheet](04-where.md#query-a-trip-while-editing) keeps that view when typing starts. The model method needs a temporary read capability. [Q-09](README.md#q-09) asks whether that capability should appear in its signature.

```swift
// Pass the read-only view explicitly.
let proposal = try await sheet.preview { view in
    let account = try await view.fetch(Account.self, id: .primary)
    let plan = try await view.fetch(account.plannedStays)
    return try await plan.previewMove(for: id, movingTo: day, in: view)
}
```

```swift
// Bind the same view for this operation, as in WhereModel.swift.
let proposal = try await sheet.preview {
    let account = try await SyncContext.current.fetch(Account.self, id: .primary)
    let plan = try await SyncContext.current.fetch(account.plannedStays)
    return try await plan.previewMove(for: id, movingTo: day)
}
```

Passing the view makes it clear what the helper reads. A scoped binding avoids passing it through each helper. Both need the same lifetime check. If a delayed task resumes after the preview ends, even before the traveler closes the sheet, its read authority has expired.

| Step | Binding and effect |
| --- | --- |
| Preview March 12 | Read the sheet, including Spain from the parent. Reject writes. |
| Wait for confirmation | No preview binding. The calendar still shows March 10. |
| Confirm and call `sheet.apply(proposal)` | Bind a private child. Apply both dates or neither. |
| Accept the sheet | Give the editor one pending commit. A late callback cannot use either closed scope. |
| Save the parent | Validate the draft and publish one complete result. |

A nested action gets its own child. A short transaction uses the same convention. Keep explicit handles for editing, saving, undo and observation. Validators, merge policies and [derivations](#one-query-for-three-uses) receive only their declared inputs. None inherits the editor’s context.

Try a task-local binding to a short-lived identifier, following the [existing store’s scoped transaction IDs](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L721-L731). Keep the mutable state isolated. Check the operation, admitted copy and permitted access at the point of use. Expire the binding when the operation returns, throws or is cancelled. Restore the enclosing binding on exit. A missing or expired binding must fail without falling back to a parent or root.

Test two sheets in parallel. Read a different destination in each. Try a write from a preview, a detached call with no binding and an inherited [task-local value](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0311-task-locals.md) used after the scope ends. Reject all three even if another sheet is now open. Verify a nested failure restores the parent and an account switch invalidates both.

### What each revision tells us

Consider a stay with [field merging enabled](#which-changes-compete). The phone changes France to Spain. The tablet independently extends the same stay to March 12. Both devices should refresh the stay once the edits meet. Choosing either device’s entire object as the winner would lose one change.

CloudSyncKit tracks three levels of revision for saved edits. WhereCore can compare an opaque object revision with the one an editor opened. It never has to maintain a clock. The [snapshot revision](#when-does-a-snapshot-advance) selects a consistent view across objects and relationships, including any staged work.

| Level | Question it answers | After the two saves meet |
| --- | --- | --- |
| Commit | Which changes were saved together, and what prior history did they share? | The phone and tablet each made one independent save. Both keep their identities on retry. |
| Object | Is this still the version of the stay the editor read? | The combined stay differs from both starting drafts. Recheck affected previews. |
| Field | Who chose this value and which earlier edits could it replace? | Spain retains the phone’s revision. March 12 retains the tablet’s. Arrival keeps its original revision. |

An [unchanged calendar](04-where.md#prove-one-workflow-before-moving-the-rest) can hide a new conflict that changes the next preview. Make that change detectable when checking the editor’s baseline. Preserve field authorship even if the object revision changes. A retry of the same save with no new evidence must leave the baseline valid.

**Share one version vector on the outer commit.** For each writer, it summarizes the history common to the edits in this save. Keep the original field and child identities. Where an edit used a different starting revision, carry enough extra information to recover that difference. A background download before Save cannot expand what an earlier edit was based on.

Start with a stay on March 9–10. Sheet A moves arrival to March 1. After accepting A, the traveler opens sheet B and changes departure to March 8. The outer save publishes March 1–8.

Suppose both sheets started with all phone saves through 4 and tablet saves through 2. CloudSyncKit can record that common history once as `{phone: 4, tablet: 2}`. B also used A’s March 1 arrival inside this tree. The vector alone cannot identify that revision. Losing it could make B appear to have saved the impossible range March 9–8. Check [what the receiver can recover](03-transport.md#send-one-outer-commit).

### Declaring a linked move

The traveler can move a shared day or change just one stay. Matching dates alone cannot tell us which they chose. The caller supplies the confirmed change, including [which stays participate](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift#L72-L81).

| WhereCore declaration | What it checks |
| --- | --- |
| Model | Each `PlannedStay` has valid windows in order. |
| Owning model | `PlannedStays` can check rules across its members, such as whether both selected stays belong to this plan. Overlapping stays are allowed. |
| Action | `MoveSharedDay` declares its mutation, participants, required inputs, validation and failure policy. The two selected endpoints must move together. |

An action can also span separate branches. For example, [Reset to GPS](../../Apple/Apps/Where/WhereCore/Sources/Journal/DayJournal.swift#L271-L287) clears a manual override and resets the relevant sample corrections together. No extra persisted parent is needed to group that work.

The same action can run in a short transaction. In this example `proposal` came from a preview on the root. Recheck it inside the transaction. A sheet proposal cannot be applied to a different draft.

```swift
try await root.transaction { context in
    try await context.apply(proposal)
}
```

Require explicit `SyncAction` conformance. The protocol requires `func apply() async throws`. The `@SyncAction` macro describes the participating models and the `@LinkedFields` declarations identify the protected endpoints. Calling `proposal.value.apply()` directly has no matching action child, so `SyncContext.current(for: self)` must fail before either edit. Require a diagnostic for an incomplete declaration when registering the model.

Run the action in a child context. It may set the first departure to March 12 while the second arrival is still March 10. Validate the complete change before accepting one nonempty child commit. A thrown error or failed check leaves the caller’s draft unchanged. Neither caller registers rules. Recheck the preview at save time. A missing rule must never turn a confirmed move into two independent edits.

The [ownership tree](#who-owns-a-stay) says which objects live together. The [commit tree](#what-the-commit-tree-preserves) records what the traveler can undo together. In this example the nesting is `Editor → Sheet → MoveSharedDay → both endpoints`. Applying the action gives the sheet one undo step. Saving that sheet wraps the action in one child of the editor. Undoing the sheet removes its entire subtree. Only the outer save can publish it. Repeat with one action composing two others and fail the second. Neither may reach the caller.

### Which fields does the action link?

**WhereCore declares the endpoints explicitly.** Imagine a version of `MoveSharedDay` that also saves a note explaining the change. The note belongs in the same atomic save. Editing it later must leave the dates linked. Inferring the link from everything the action wrote would let a spelling correction split the trip.

[WhereModel.swift](WhereModel.swift) shows the full declaration with the owner, both writes, the shared-day validator and its failure policy. The excerpt below highlights just the link.

```swift
@SyncAction(owner: \.plan)
@LinkedFields(\.first.departure, \.second.arrival)
struct MoveSharedDay: SyncAction {
    let plan: PlannedStays
    let second: PlannedStay
    let edit: PlannedStayEdit
    var first: PlannedStay { edit.original }
    // Initializer, mutation and validation omitted.
}
```

| In the illustrative move | What CloudSyncKit needs |
| --- | --- |
| Validate both stays | All [four date windows](#what-travels-with-an-edit), including the two unchanged windows. |
| Publish and undo the action together | Both changed dates and the hypothetical note. |
| Protect the shared day during merge | Only the first departure and second arrival named by the declaration. |

The action validator checks that the two endpoints match. The declaration identifies which edits can later release that requirement. Bind the two participant roles to the specific stays in this action. Neither sharing a commit nor reading a field for validation creates a link.

### When a later edit can leave a gap

**Use the revision the traveler edited.** If that revision already includes a linked move, a deliberate change to either endpoint automatically releases the requirement to keep the two dates together. Changing only the second stay’s arrival is enough. The caller need not identify the earlier action or ask the traveler to break the link. Check the original action as authored. Model and owner rules still apply to the result.

Start with the first departure and second arrival both on March 10. At 09:00 UTC the phone moves them together to March 12. At 10:00 UTC the tablet saves March 13 as the second arrival, leaving the first departure untouched. Field selection proposes the same dates in both runs.

| Revision used to edit the second arrival | Proposed departure / arrival | Expected behavior |
| --- | --- | --- |
| March 10, before the move | 12 / 13 | The edits are concurrent. Protect the [confirmed move](#which-rule-still-fails-after-merging) against the split. |
| March 12, from the linked move | 12 / 13 | Allow the gap on the usual Save. Keep the phone’s departure revision and author. |

If the move arrives while the draft is still open, [recheck the preview](04-where.md#prove-one-workflow-before-moving-the-rest) with the traveler. A background download alone cannot change the basis of the draft. Once saved, the edit retains its original basis on every retry. An unrelated region edit, a no-op or automatic merge selection cannot release the link.

Try the deliberate gap both across saves and as a second child in the same editor. In the latter case, undo the second child before saving. The linked 12 / 12 and its protection must return together. Verify the distinction [after retirement](03-transport.md#retire-a-whole-commit-tree).

### One save, two shared days

**Move both neighbors in one atomic save. Keep the two links independent.** A traveler reschedules the middle stay B and confirms both neighbors in [Where’s preview](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift#L37-L74). These illustrative dates are all in March.

| State | Stay A | Stay B | Stay C |
| --- | --- | --- | --- |
| Before editing | 1–10 | 10–15 | 15–25 |
| Save B with both neighbors | 1–**16** | **16–20** | **20**–25 |
| Reopen B, deselect moving A and change only B’s arrival | 1–16 | **17**–20 | 20–25 |

The first save uses [one `RescheduleStay` action](#when-to-use-one-action) to change four endpoints. Link A’s departure to B’s arrival and B’s departure to C’s arrival. Undoing the pending action restores all four endpoints and removes both links. If either move fails, the editor accepts neither.

The change from 16 to 17 releases only the first link. Here a gap means the stays no longer share a travel day. March 16 and 17 are consecutive, so the calendar still covers both days.

To check the second link, let the Mac save C’s arrival as March 21 at a later time with B deselected. Both proposals below leave all three stays individually valid.

| Arrival the Mac edited | Can Where show B ending on March 20 and C starting on March 21? |
| --- | --- |
| March 15, before the Mac saw the move | **No.** The edit competes with the B–C move. Keep the split unresolved. |
| March 20, after the Mac saw the move | **Yes.** The deliberate follow-up releases the B–C link too. |

### When to use one action

**Validate the complete reschedule in one action.** Moving B from March 10–15 to 16–20 works whichever date the traveler enters first. Entering arrival first briefly gives 16–15. The editable value can hold those dates. They cannot form a [valid stay](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift#L73-L91) or a child commit. Entering departure first gives a valid 10–20 that the traveler never chose to save.

Illustrative Swift for the preview with both neighbors confirmed. Each declaration defines a separate link. The sketch omits the mutation, validators and failure policies.

```swift
@SyncAction
@LinkedFields(\.previous.departure, \.stay.arrival)
@LinkedFields(\.stay.departure, \.next.arrival)
struct RescheduleStay: SyncAction {
    let previous: PlannedStay
    let stay: PlannedStay
    let next: PlannedStay
}
```

Stage the final values together. Check all three stays and both shared days before accepting one action commit in the editor. Neither 16–15 nor 10–20 gets a saved field revision. The caller never has to sort the changes into a valid sequence.

Use [nested actions](#declaring-a-linked-move) when each step is a complete operation that can pass validation against the parent draft at that point. For example, a traveler can accept a destination change, then reschedule the stay and undo just the reschedule. Every accepted child still passes validation. Only the outer save publishes the result.

### What if the tablet loses the date?

The proposed result for Where is provisional. Return to the [two stays](#when-a-later-edit-can-leave-a-gap) that the phone moved to 12 / 12 at 09:00 UTC. At 11:00 UTC a disconnected Mac, still showing 10 / 10, saves just the second arrival as March 14. Compare two histories after all saves arrive. Both stays would be valid with a gap.

| What the tablet saved at 10:00 | Winning arrival | Can Where publish 12 / 14? |
| --- | --- | --- |
| Changed just the arrival from March 10 to March 13 | March 14 from the Mac | No. Neither arrival edit was based on the move. The split needs resolution. |
| Changed just the arrival from the linked March 12 to March 13 | March 14 from the Mac | Yes. The tablet released the phone’s requirement to move both dates together. |

In the second run, the phone still owns the departure revision and the Mac owns the arrival revision. The tablet’s choice applies to **that particular move**. It neither approves the Mac’s date nor exempts a future linked move between the same stays. Keep enough evidence to recover the choice when the tablet’s date loses. Do not create another user action or another save.

Repeat with no tablet save, then with the tablet correcting only the [hypothetical note](#which-fields-does-the-action-link) after seeing March 12. In both cases the split must stay unresolved. A change to the second stay’s departure alone must have the same result, even though the validator needed that date.

### What does the decision apply to?

Consider a manual day. GPS recorded Ontario. The phone says “replace the day with Quebec” and the tablet says “add New York.” Suppose a future merge selects the tablet’s “add New York” instruction for the regions. Where’s [reporting rules](../../Apple/Apps/Where/WhereCore/Sources/Days/DayAggregator.swift#L227-L240) would then count **Ontario and New York**. Carrying over the phone’s instruction to replace GPS would count New York alone. Nobody chose that result.

The [linked action](#which-fields-does-the-action-link) governs one earlier move. For the manual day, one proposal is to group the [manual entry’s mode](../../Apple/Apps/Where/WhereCore/Sources/Days/DayPresence.swift#L15-L19) with the regions it qualifies. The note and its author must survive an [independent region edit](../2026-11-29-region-selection/03-manual-day-edits.md#replay-the-offline-cases). Choosing today’s entire manual day as one value could lose that note. Keep compatible additions and leave the choice between competing overrides open.

For the linked stays, record the proposed release against the specific move it ends. It could then survive independently of the winning date.

## Describe the sync model

The [first registration example](https://github.com/kyleve/Stuff/blob/a2a356da21440dbeff1bbe13567560da0bcb3fac/Plans/2026-12-18-cloud-sync-kit/WhereDatabase.swift#L11-L38) listed every stored type. The [revised sketch](WhereDatabase.swift) starts from `Account.self` and follows the declared ownership tree. This would register types even when a collection is empty or an optional child is absent. It would never follow arbitrary references, create an Account or give it special lookup behavior.

Compare these alternatives for the same sample schema. Actions and migrations stay explicit in both.

```swift
// Enumerate each stored type at the database boundary.
let models = [
    Account.self, PlannedStays.self, PlannedStay.self, SyncedSettings.self,
    Devices.self, Device.self, Device.Settings.self, GPSRecording.self,
    LocationSample.self, SampleAttributionRevision.self,
    Regions.self, RegionSettings.self, RegionSettings.Appearance.self,
] as [any SyncedModel.Type]

// Or generate the same set from the owned relationships.
let modelsFromOwnership = ModelRegistration.ownedTree(from: Account.self)
```

An explicit list gives a single place to audit. It also makes a developer name `Device.Settings` a second time after declaring it on `Device`. Starting from the ownership tree removes that step but needs useful diagnostics for missing declarations. The choice stays open in [Q-09](README.md#q-09).

Generate the same descriptor for both examples. Compare it with the frozen bundle in CI and at construction before opening a file. Reject duplicate IDs, missing owned types, unresolved references, missing actions and missing migration steps. Omit `Device.Settings` from the list, then break its ownership declaration separately. Check the diagnostic for each. If a generator misses both the declaration and descriptor, the independent [historical fixture](03-transport.md#replay-past-models) still needs to catch the loss. Validators and merge policies come from their declarations.

The initial proposal has no predecessors. The [illustrative visit conversion](#migrate-ordinary-domain-objects) belongs in the destination schema with `DayVisit` and `migrations: [ConvertSameDayStays.self]`. Registering a transition describes what the store can do. It grants no authority to advance the shared version.

An older tablet can safely change a stay's departure without understanding its new display color if the edit preserves the color and its revision. Ignoring a new field that excludes the stay from day counts would show incorrect totals. Optionality alone cannot tell these cases apart.

Try generating a deterministic description of the synced model from WhereCore's declarations. CloudSyncKit supplies the generator and comparison tools. WhereCore owns the bundle, the intended compatibility of each change and the expected outcomes. This example shows the bundle at [schema revision 002](04-where.md#when-to-freeze-the-model).

```text
Where.cloudsyncmodel/
  Current.json
  Versions/001.json
  Versions/002.json
  Fixtures/001/
  Fixtures/002/
```

In this sketch `Current.json` points to 002. A developer changing the model generates the next snapshot, updates the pointer and adds fixtures. The proposed files can evolve in review. The snapshot and fixtures become immutable on merge to `main`. The pointer can advance. An unrelated change leaves all three untouched.

Include the model’s current declared data version in the snapshot. WhereCore owns that declaration, as it does today with [`DataModelVersion.current`](../../Apple/Apps/Where/WhereCore/Sources/Compatibility/DataModelVersion.swift#L9-L20). CloudSyncKit uses it as the [starting minimum](03-transport.md#which-data-version-starts-a-history) for a brand-new history. A compatible change can advance the schema revision and leave that number alone. There is no need to construct a historical model to create a fresh store.

Include stable model and field IDs, encodings, defaults, stable relationship IDs, ownership, cardinality, [member lifetime](#how-long-does-a-saved-region-live), deletion rules, compatibility requirements and the identities and versions of actions, merge policies, validators, failure policies and [migrations](#migrate-ordinary-domain-objects). Include each validator’s [declared inputs](#what-travels-with-an-edit) so a change to the required evidence gets a compatibility review. Record each group's effective [rule for hidden edits](#when-a-hidden-arrival-can-return), even when it uses the default. Retain retired IDs so an old device's field cannot acquire a new meaning. Omit incidental Swift names, declaration order and build metadata when they have no effect on stored data or behavior.

Version [which changes compete](#which-changes-compete). Record the effective choice of whole object or independent fields, the fields in each group and how each to-many relationship resolves membership. For [linked actions](#which-fields-does-the-action-link), record the participant roles and stable field IDs in each declared link separately from the validation inputs. Resolve inherited defaults in the snapshot. A library upgrade can change the winner without changing a single Swift declaration.

For persisted calculations, review the declared inputs, outputs and rule versions alongside the model. Use the same descriptions to [show dependencies and reject cycles](#which-changes-matter). A change to a view’s private query alone leaves the synced model unchanged.

Require an explicit compatibility decision for a changed rule. Compare two models with identical fields but different rules for same-day stays. A descriptor cannot detect every change inside a Swift function. Pair declared rule versions with [historical behavior tests](03-transport.md#replay-past-models).

### Adding a synced field

Require a compatibility argument for **every new synced field**. Leave it off an optional field and require a build diagnostic naming the declaration, just as for a missing validation policy. There is no implicit upgrade or permission to ignore a field.

Consider the [color and exclusion additions](04-where.md#when-to-freeze-the-model). Here 7 is the minimum **data version** needed to interpret the exclusion. The bundle records that model as schema revision 004. The spellings below are illustrative.

| Choice | Promise made by WhereCore | Check owned by CloudSyncKit |
| --- | --- | --- |
| `.preserveUnknown` | An older client can still interpret, validate and edit the stay correctly without the color. | Carry the opaque value and its revision through edits, retries and consolidation. Never reauthor the color. |
| `.requiresVersion(7)` | Readers must understand the exclusion to count days correctly. | Keep the requirement with the data. Block unsupported access before running domain rules. |

The newer writer must encode enough information for a supported older client to enforce the choice without knowing the field's Swift name. A missing record in a partially received commit still blocks publication. A client that drops unfamiliar data on save cannot qualify for the first row.

**Reading the other direction.** A new reader also needs to interpret a stay created before either addition. First verify the old record is complete and the writer could legitimately omit the field. A partial download, an explicit clear and a field that never existed have different meanings.

| Field absent from the old model | What the new reader does |
| --- | --- |
| Optional display color | Read `nil`. An explicit clear still has its own revision. |
| Required exclusion with an explicit fallback of `false` | Keep counting the stay as before. |
| Required field without a safe fallback | Require a migration before using the affected data. Never invent a value. |

Illustrative additions from two different schema revisions, shown together for comparison.

```swift
@Synced(.latestEdit, compatibility: .preserveUnknown)
let displayColor: String?

@Synced(.latestEdit, compatibility: .requiresVersion(7), missing: .use(false))
let excludedFromDayCounts: Bool
```

The fallback supplies a value for reading. It creates no edit, author or timestamp. Saving a different field leaves the original absence intact. A required addition with no fallback needs an explicit migration plan and evidence that the data can be converted before adoption. Scope the first implementation to Where’s transitions.

### Migrate ordinary domain objects

Today a [planned stay](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift#L82-L91) can arrive and depart on March 10. Suppose a future release represents an exact same-day stay as a planned `DayVisit` and leaves every other stay unchanged. The migration must read the old stay first because the new `PlannedStay` initializer rejects exact same-day stays.

In this illustration only exact endpoints qualify. An arrival window of March 9–10 and a departure window of March 10–11 still describe a stay, even though they touch. This rule is separate from the color and exclusion examples.

**WhereCore declares the transition between two model revisions.** For each incompatible change, identify how to read existing data and handle edits still queued on older devices. Use an automatic rule when a declared fallback suffices. A change to how days count may need an upgrade with no stored values to rewrite. Declare a [failure policy for each migration](#how-a-migration-handles-failure). For a custom conversion, declare ordered deterministic mutations. Identify destructive steps explicitly. A validation error never authorizes deletion.

Each device runs the same declared mutations in its own private CloudSyncKit migration context. Give WhereCore ordinary domain values valid under the source model and the familiar [editing and relationship operations](#proposed-context-api) for the destination model. Keep database rows, serialized commits and transport details inside CloudSyncKit.

Illustrative Swift for one conversion. `OriginalTrips` and `TripsWithVisits` name source and destination model snapshots. Their minimum data versions are 6 and 7 respectively. The transition carries unchanged stays forward. The sketch omits registration and the mapping of references.

```swift
@SyncMigration(from: OriginalTrips.self, to: TripsWithVisits.self, onFailure: .reject)
struct ConvertSameDayStays {
    func migrate(_ stay: OriginalTrips.PlannedStay, in context: MigrationContext) async throws {
        guard stay.arrival.isExact, stay.departure == stay.arrival else { return }
        var plan = try await context.editableOwner(of: stay, as: TripsWithVisits.PlannedStays.self)
        try plan.replaceStayWithDayVisit(stay)
        try context.update(plan)
    }
}
```

The owner replaces the stay with one visit for the same region and day. Derive the visit’s identity consistently from the original stay and update its references together. A retry or a second device must identify the same visit. Never assign a new edit time based on when a device upgraded.

**A migration is local work.** Once the device verifies the [shared transition](03-transport.md#one-upgrade-independent-local-migrations), it can install the converted values without waiting for another device’s database. Converting an accepted stay preserves the original edit revisions and creates no user commit or upload. A real offline save still needs reconciliation. Keep its authored tree and identity through [recovery](03-transport.md#the-same-edit-on-either-side-of-an-upgrade).

**Preparing an upgrade does not install it.** Before requesting [activation](03-transport.md#validate-the-history-before-publishing), the initiating device builds a private candidate from the complete verified shared state. Run the real migration and destination validators, including relationship checks. Keep the current store intact, the candidate invisible and the export queue unchanged. Local drafts and unconfirmed edits cannot fill gaps in shared data or make a failing conversion pass.

After verifying the accepted transition, try installing the validated values and the model revision they now use in one local transaction. Bind both to the verified account, history, generation and covered commits. Recheck the account, session, generation and transition before installation. Preserve pending work separately. Crash before and after installation. Retrying from the old state and reopening the installed state must both leave one visit and the same outstanding saves. Never mark a queued v6 commit as converted just because the local database now uses v7.

As with an [action](#declaring-a-linked-move), intermediate drafts can be invalid. Validate the complete destination change before committing. Interrupt the conversion between removing the old membership and adding the visit. After restart require a complete, validated result or the intact source available for recovery. Keep the user context closed until the required baseline is valid. [Handle pending edits](03-transport.md#the-same-edit-on-either-side-of-an-upgrade) as complete outer commits.

### What can a retry reuse?

After a [publication conflict](03-transport.md#when-recording-keeps-changing-the-history), a previous validation proves only the revision it checked. Reuse individual results whose inputs and rules are demonstrably unchanged. Recompute affected owners, relationships, aggregate checks and quarantine decisions. An arbitrary migration with unknown inputs requires a full rerun. This adds no general read tracking requirement.

For example, if the declared stay conversion depends only on stays, new GPS samples can leave those conversions intact. Process the samples and rerun any checks that consume them. Now include a change extending the March 10 stay to March 11 in the same batch. Retaining the old day visit would be wrong. Require one overnight stay and correct references. In another run include a stay that fails under `.reject` and require no publication. Compare with a clean migration at the new revision, including original authors, failure decisions and validation results. Keep all reused work private until the verified upgrade.

### How a migration handles failure

**WhereCore chooses the policy for each migration.** Omitting a stay could change a report. If an optional nickname cannot be converted, Where can still identify the device by its hardware name. Neither the field’s optionality nor a store setting decides which outcome is safe. Include the policy in the versioned model. The Swift names below are illustrative.

| Declaration | What CloudSyncKit does with a complete input that fails conversion |
| --- | --- |
| `onFailure: .reject` | Stop the migration, discard the private changes and retain the original input. A failure preparing the shared history prevents publication. |
| `onFailure: .quarantine` | Roll back the failed mutation, keep the original input recoverable and apply the migration’s declared fallback. Continue only if the complete result passes validation. Otherwise reject. |

The migration policy handles a failed conversion. The destination [validators](#when-a-failure-policy-runs) still check the whole result. A failed final check cannot be turned into a request to quarantine more records.

Quarantine must be deterministic. Preserve the original value, identity, revisions, authorship, relationships and the migration that failed. Make the condition distinguishable from a missing, cleared or deleted value. A [fallback display name](04-where.md#when-one-record-cannot-migrate) cannot become a new edit or tombstone. Keep linked changes atomic. If a fallback would break a required relationship or omit a day from a report, reject the migration.

Recover a delayed part of a commit before trying conversion. A [missing migration](04-where.md#check-migrations-before-merge), lost authority or a device running out of space cannot select quarantine. If installation fails after acceptance, keep that device locked and retry locally. The accepted version stands.

### When a quarantined value can return

**Only a later, explicitly declared migration can repair quarantined data.** Reopening the app, syncing, retrying delivery or installing a different build cannot independently restore the value. Replaying the declared repair after an interruption must give the same result.

Check the revision the repair targets. If that value is still quarantined and the repaired result validates, recover it with its original authorship. If the traveler has since replaced it or explicitly cleared it, preserve that decision and its revision. A change to the surrounding object alone cannot tell us whether the traveler edited the quarantined value. Check the recorded edits and decisions. An unrelated change does not cancel a repair. A repair cannot win a conflict merely by running later.

For a [device nickname](04-where.md#what-does-clearing-a-nickname-save), displaying the hardware name is a read. An explicit clear while that fallback is visible is a decision. Give it a revision that supersedes the quarantined revision even though the text on screen stays the same. WhereCore determines which action the traveler took. CloudSyncKit preserves its meaning through [checkpoint recovery](03-transport.md#quarantine-through-a-checkpoint).

## When to validate

An editable value can be incomplete while someone types. At Save, check what the author is committing against the state they edited. Check the proposed result again against the receiving context, including any linked changes. Merge policies choose among competing edits. Validators decide whether a proposed result is permissible. Even a save with no conflicts must pass validation.

Consider three requests involving the same impossible stay. These illustrative examples use exact days in March.

| How the proposal arose | Proposed dates | Response |
| --- | --- | --- |
| One editor enters arrival 9 and departure 8. | **9–8** | There is no competing edit. The declared `.reject` policy refuses the save. Keep the draft editable. |
| Starting at 1–10, the phone saves 9–10 and the offline tablet later saves 1–8. | **9–8** | Both authors saved valid stays. The [date policy](#which-dates-should-survive) selects 1–8. The result passes validation. No failure policy runs. |
| Starting at 9–10, sheet A saves arrival 1 and sheet B saves departure 8. The parent requests undo of A alone. | Removing A while keeping B would give **9–8**. | Refuse the [out-of-order request](#rolling-back-a-child) before merging or validating. Leave the draft at 1–8. |

WhereCore supplies deterministic, side-effect-free rules. A [static validator](README.md#what-crosses-the-boundary) can check the two proposed windows. The existing [PlannedStay.validate()](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift) also checks each window and the region. Keep those checks, including after decoding. A rule spanning two stays must see both proposed stays and the confirmed scope of the move in one consistent view. It cannot infer a link from equal dates alone.

CloudSyncKit runs the same domain rules for a sheet save, a short transaction, an outer save and a complete import. For a sheet, apply its proposal to the [accepted work in the parent](#saving-the-trip) and validate that candidate. The parent’s private input stays pending. The outer save rechecks the surviving tree against the current root. A local failure leaves the receiving context unchanged and creates no commit, notification of a successful save or upload. Keep the draft for correction while permitted. An import keeps unresolved evidence staged and never creates a local edit. [Missing inputs and unsupported versions](#observe-a-result-across-types) must be handled before invoking a policy.

A [local count limit](#how-many-members-can-a-relationship-have) governs authoring a membership change. Check the proposed result as a unit when accepting a child, then recheck against the latest local membership in the outer save transaction. If the last slot filled while the editor was open, reject a net addition with the draft intact. On import, merge the links and run the domain validators. Do not reapply `.local` to edits that already committed on another device.

### What travels with an edit?

The traveler moves the shared day between two stays from March 10 to March 12. The [date validator](README.md#what-crosses-the-boundary) needs both windows of each stay. For this rule, the commit carries four date windows and changes only two. These illustrative days stand for complete date windows.

| Stay | Authored edit | Unchanged input carried with its original revision |
| --- | --- | --- |
| First, March 1–10 | Departure becomes March 12 | Arrival March 1 at revision 17 |
| Second, March 10–20 | Arrival becomes March 12 | Departure March 20 at revision 42 |

WhereCore declares the fields a validator needs and identifies the two stays in the confirmed move. CloudSyncKit takes the required values from the same view it validated. Include each unchanged input’s actual value, object and field identity, original revision, author and time. The caller supplies no separate list of reads. Reading an unrelated stay while editing adds nothing. If a field was legitimately absent, preserve that absence and the applicable model version. A read fallback creates no field revision.

For `MoveSharedDay`, the owner also checks membership of the two named participants. Carry their membership evidence for that plan. Looking at the other stays to find a unique neighbor is part of the local confirmation check. That lookup does not make the whole collection an input to the imported action.

The receiver can check the authored pairs from the commit alone. Carrying March 1 does not create a new arrival edit, settle a conflict by itself or give March 1 a later timestamp. If the tablet independently moved arrival to March 5, [the two stays can now read 5–12 and 12–20](03-transport.md#verify-the-original-dates).

If the combined dates are invalid, a [pair fallback](#which-dates-should-survive) can select the pair the author validated. Check the complete merged result against the receiver’s state before applying it.

For the [two pending sheets](#rolling-back-a-child), A changes arrival from 9 to 1 and B changes departure from 10 to 8. B validated against A’s March 1 and its revision. Using the root’s March 9 would make B appear invalid. Check both authored pairs on outer save and retry after restart. In a separate run undo B first. No edit or validation evidence from B may enter the export.

### When a failure policy runs

A validator may run several times while a merge tries different combinations. A failed check inside `.mergeIfValid` lets the merge try its fallback. In the [March 9–8 merge](#when-to-validate), rejecting the entire commit at the first failed check would discard a valid solution.

Require a failure policy for **every declared validator**. The [model sketch](README.md#what-crosses-the-boundary) puts `onFailure: .reject` beside the rule. Alternatively, generated registration could require one argument per validator. Add a second validator to a model that already has one. Require a compiler diagnostic identifying the missing policy on the new validator. Supply it and check that the same example compiles. A shared policy can serve many validators. There is no implicit default.

Use the declared policy only if the operation still fails validation after the applicable merge rules have finished. When there is no eligible merge, as with a directly authored invalid stay, the failure is already final for this attempt. Missing records, unsupported versions and lost authority follow their own paths. None is a failed domain rule.

A policy can simply reject the operation. A policy that requests intervention must also name an immediate fallback, for example `.requestResolution(fallback: .reject)`. Rejecting the proposal preserves both the receiving state and the unresolved input.

A custom rule can inspect the failed check and the operation, such as save or rollback. Keep it deterministic and free of side effects. It cannot select values, change the draft, start a second merge or bypass validation. Where decides what to present. A corrected retry must pass validation again.

### Rolling back a child

**Undo the newest pending commit or cancel the whole context.** Each context orders its own pending commits by acceptance. Undo removes one entire subtree, including any commits nested inside it. A caller that wants two undo steps can save two smaller, individually valid child commits into the same editor. Both can still reach the root in a single outer save.

Start at March 9–10. Move arrival to March 1, then departure to March 8. Compare two ways to group those edits before saving the editor. The calendar stays at March 9–10 throughout.

| Pending commits in the editor | Current draft | First undo | Second undo |
| --- | --- | --- | --- |
| One sheet saves both dates together | 1–8 | **9–10** | Nothing left |
| A saves arrival, then B saves departure | 1–8 | **1–10** | **9–10** |

In the second row, reject an attempt to undo A first. Repeat with an unrelated destination change in B to show that order alone decides.

**What if the parent stages a departure change directly after A?** The proposed editor requires the traveler to revert that newer staged change before undoing A. Typing in a detached copy has no effect on the undo stack. If the caller submits it after Undo, recheck its original basis. To give the departure its own undo step, make that change in a separate child as in the second row.

For an eligible undo, recompute the remaining draft against the current authorized baseline. If the region advanced from France to Portugal while a sheet showed Spain, undoing Spain should reveal Portugal. Recheck the expected commit, draft, access and validation when applying the result. Either apply the whole result at once or leave the draft and pending commits intact.

In a manually refreshed editor, try treating Undo as an [advance](#advance-an-editor-with-work-in-progress) and removal of the child in one step. The editor would show Portugal. A separate reader holding the old snapshot must still see Spain. Confirm this interaction under [Q-09](README.md#q-09).

Pause undo of A while the parent stages an unrelated region change. A is still the latest commit, so checking its identity alone could lose the region change. Refuse the stale undo and keep both changes. Also test a failed validation, a duplicate undo and a newer commit arriving during undo. None may remove the wrong work or publish a partial result.

Keep the explicit membership, revisions and endpoints needed for [complete delivery](03-transport.md#what-must-the-receiver-know). Newest-first undo requires no automatic tracking of reads and writes between commits.

## Which dates should survive?

Both devices start with March 1–10. The phone changes arrival at 09:00 UTC. The offline tablet changes departure at 10:00 UTC. In both examples the tablet validated March 1–8. The dates below are the proposed outcomes for an isolated stay.

| Phone saved | Tablet saved | Independent field choices | Publish on every reader |
| --- | --- | --- | --- |
| March 5–10 | March 1–8 | March 5–8 is valid | **March 5–8** from both devices |
| March 9–10 | March 1–8 | March 9–8 is invalid | **March 1–8** from the later date edit |

Always choosing a whole range would lose March 5 in the first row. Keeping whichever valid edit arrived first left devices disagreeing in [phase 01](experiment-results.md#two-unresolved-outcomes). The proposed fallback chooses the latest eligible, valid pair the author saw when saving a date. An unrelated region change at 11:00 neither advances that pair's time nor gets rolled back with the dates.

### When a hidden arrival can return

The tablet knows about the phone's March 9 arrival and shows **March 1–8** after automatic fallback. A traveler extending that stay expects to keep March 1. Otherwise a departure edit could move arrival by eight days, even years after the conflict.

**Saving a change to either date accepts the displayed range for the conflicts already reflected in the editor's baseline.** Preview **March 1–12** and let the usual Save confirm it. Record which alternatives that save settled and the exact pair used for validation. Only departure gets a new field revision. March 1 keeps its original identity, author and time.

Compare these runs starting with the same display. In each run the tablet knows about the March 9 edit. A separate device that saw only the original 1–10 can independently extend departure to March 12 at 11:00 UTC, after the tablet's 10:00 edit.

| Action on the tablet | Who extends departure to March 12? | Final dates after sync |
| --- | --- | --- |
| Save the extension from the displayed range | Tablet | **1–12**. The save settles the known March 9 edit. |
| Open and close the editor, or save without changes | Separate device | **9–12**. Neither operation settled arrival. |
| Save a destination change only | Separate device | **9–12**. The destination survives too. |
| In a separate test, supply an explicit choice of March 1 through the context | Separate device | **1–12**. The [decision](#when-the-traveler-keeps-the-displayed-dates) covers the phone edit even without a date change. |

An automatic fallback alone creates no decision or resolution issue. The last row tests the effect of a deliberate decision without adding a prompt to Where. A failed save, cancellation or changing departure back to March 8 before saving has no effect on the conflict.

A sheet's acceptance stays in its parent until the outer save. If the parent undoes the child or reverts the only date change first, it removes that acceptance too.

**Keep the scope of the preview.** An edit absent from the baseline still competes, even if its value matches a settled alternative. Recheck that scope, the result and any affected neighbors through commit. If new evidence would change the result, preserve the draft and show the revised preview before saving. A retry must never broaden what the original save accepted.

WhereCore declares the behavior per [conflict group](README.md#what-crosses-the-boundary). For stay dates use `.acceptDisplayedOnEdit`. The alternative `.reconsiderWhenValid` would preview and save **9–12** in the first row. Both names are illustrative. Changing the rule requires [version checks](03-transport.md#validation-across-versions). Neither rule can revive a malformed, undone or superseded edit.

### One policy interface

Use the same selection interface for a whole object and for the fields and groups a model opts into. In the [stay declaration](README.md#what-crosses-the-boundary), `Dates` holds an arrival window and a departure window. Each is an exact day or a range whose bounds move together. A conflict group controls which values can be selected together. A commit controls which effects become visible together and can span several such groups and stays.

CloudSyncKit checks ownership, compatibility and completeness, then validates the authored inputs before invoking a merge policy. It removes superseded edits from contention, keeps relevant concurrent alternatives and prepares a read-only `MergeContext<Value>`. A policy sees the proposed field choices and eligible authored candidates with original times, authors and revisions. A grouped candidate includes the other window validated for publication. [Undoing the newest child](#rolling-back-a-child) must leave no candidate from that child.

In the [original conflict](#which-dates-should-survive), the proposed pair is March 9–8. The authors validated March 9–10 and March 1–8. The tablet’s 10:00 departure edit wins the pair under `.latestEdit`. March 1 is no longer a contender for arrival on its own, yet remains part of that pair with its original revision and author.

The proposal may contain reversed dates, so evaluate it as a pair of windows before constructing a validated `PlannedStay`.

**WhereCore customizes selection by supplying a merge policy.** A `MergePolicy<Value>` is a reusable rule. Built-in and custom policies take the same context and return a `MergeResolution<Value>` selecting supplied candidates or their existing fields. For example, the standard rule could use the same operation available to WhereCore. This is illustrative Swift.

```swift
extension MergePolicy {
    static func mergeIfValid(otherwise fallback: Self) -> Self {
        .custom { context in
            if context.isValid(context.merged) {
                return .use(context.merged)
            }
            return fallback.resolve(context)
        }
    }
}
```

Here `context.isValid` asks CloudSyncKit to run the declared rules scoped to this group. For the two dates it uses the same rule that rejects a directly authored March 9–8. Run the fallback only when independently valid competing edits combine into an invalid group. Offer only eligible valid authored pairs. A missing required input, unsupported rule or empty set of alternatives cannot trigger an arbitrary selection. Always check the complete result, including constraints outside the group, even if the policy accepts the proposal.

| Standard rule | Selection |
| --- | --- |
| `.latestEdit` (default), `.earliestEdit` | Choose the later or earlier original UTC edit among the remaining candidates. For an exact tie prefer the greater original commit ID shared by the linked edits. Nesting cannot replace it with the parent's ID. |
| `.maximum`, `.minimum` | Select an existing extreme of a comparable value. |
| `.preferNonNil` | Prefer populated optional values among concurrent alternatives. An observed, deliberate clear supersedes the previous value before this comparison. |
| `.mergeIfValid(otherwise:)` | Use the proposed combination if valid. Otherwise run the supplied fallback on the authored alternatives. |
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
- Repeat [both phase 01 stalls](03-transport.md#can-a-complete-set-of-commits-still-stall) on disk. A local save that changes the outcome must reconsider waiting imports, just as a new download would. Verify after reopening the file and without unrelated writes. Check what the editor had already seen before applying the [displayed-date rule](#when-a-hidden-arrival-can-return).
- Check that every selection came from the offered inputs. Preserve each field's original identity, author and time. Replaying the phone edit alone leaves March 1–8 unchanged and queues no upload.
- Reopen the store before [extending departure](#when-a-hidden-arrival-can-return). Check all four outcomes after restart and a duplicate phone edit. Compare with [an unseen edit of the same value](03-transport.md#two-deliveries-of-march-9). A retry cannot change the result or its author.
- Replay the [01b traces](../../Specifications/Where/CloudSyncKitEquivalence/README.md#traces-and-results) against two stores. Keep the full history in one. Reopen the other from the checkpoint alone at each marked step. Compare the actual preview and the IDs the next Save would settle before handing either store a completed decision. When the phone and Mac both chose March 9, dropping just one can leave dates, authors and fallback unchanged.
- Reverse the roles. From 1–10, the phone shortens departure to 2 and the offline tablet later moves arrival to 5. The fallback is 5–10. Moving arrival back to 1 after seeing that fallback must keep departure at 10.
- Separately, roll the clock back before saving a new March 5 arrival from the 1–8 fallback. It must supersede the observed March 9 even with an earlier timestamp. Extending to March 12 then gives **5–12**.
- Validate the complete result with Where's declared constraints, including linked neighbors. If a required value is unavailable, stage the work and request it. If validation still fails with complete evidence after merging, apply the policies for the remaining failures and preserve the conflict for Where to resolve. Keep the last authorized snapshot or report unavailability. Publish a valid group atomically and notify observers only after durable application.
- Replay [both initial date conflicts](#which-dates-should-survive) in either order, with separate and combined uploads, after restart and on an empty reader. Require identical dates and provenance. Repeat with a later region edit and a custom preference with and without ties. Verify that a policy cannot bypass validation or create a value. [03](03-transport.md#compare-the-same-outcomes) checks mixed app versions and whether the inputs survive transmission.

### Which rule still fails after merging?

Give the date validator and the linked move validator distinguishable failure policies. Start with March 1–10 and 10–20. The phone moves the shared day to 12. The offline tablet later shortens the second stay to 10–11. Supply all required evidence and use the declared date fallback. Run both cases below through the sheet and the short transaction using [the same declarations](#declaring-a-linked-move). Neither caller registers rules.

The independent choices for the second stay give 12–11. The fallback restores 10–11, which is valid. The first stay still ends on 12. The proposed boundary is now **12 / 10**.

- **Confirmed move.** Both stays are individually valid, but this would split the confirmed move. With no further merge rule to reconcile the two stays, only the linked move's failure policy runs. Keep the conflict staged. Neither half of the move can appear on its own.
- **Neighbor explicitly excluded.** Repeat with the phone changing only the first departure. The tablet's second stay is already valid. Publish 12 / 10 as intended. No failure policy runs.

### When nobody responds

Suppose the linked move above requests resolution with rejection as its fallback. Run that fallback immediately, even on a device that never opens the editor. For an import, retain the conflicting inputs durably and keep the last authorized result marked as pending. If there is no safe result, report unavailability. Prior results can differ while the conflict remains open. On a rejected local update the caller keeps its detached copy. On a failed outer save the editor keeps staged work while access remains valid.

| While the move is unresolved | Expected behavior |
| --- | --- |
| The same outer commit also changes the destination | Keep the whole commit together. Never publish the destination alone. |
| A separate commit records a GPS sample or edits an unrelated trip | Apply it normally when access, compatibility and completeness checks pass. |
| Another save requires the disputed boundary | Hold that work until it can be validated. Continue accepting evidence that could resolve the conflict. |
| Months pass without a response | Keep the evidence. The passage of time cannot choose a winner or release a partial result. |
| A later valid correction covers both edits | Recompute the issue and any waiting work. Publish complete results and retire the issue if the failure is gone. |

Expose a typed `ResolutionIssue` through the proposed context observation API. Include the affected objects, competing revisions, failed rule, fallback and available actions. Derive it from the evidence in that context. For synced changes, compatible readers with the same inputs should derive the same issue even after restart. Dismissing a prompt is a local preference.

An issue can appear or change even when the visible dates stay the same. For an import, notify issue observers once the new evidence is durable. A failed sheet save can report the issue inside the sheet without a durable write. Neither event signals a successful save of those dates. The illustrative Swift below omits the UI that selects an issue and confirms a correction.

```swift
let issues = root.observe { snapshot in
    try snapshot.fetch(ResolutionIssue.self)
}

try await root.resolve(issue) { context in
    try await context.apply(confirmedCorrection)
}
```

Recheck authority, the issue's inputs and the preview through commit. If a newer change already resolved or altered the conflict, refresh the proposal and prevent a stale write. Otherwise save the correction as a normal validated commit that identifies the competing edits it addresses. Any incoming change can also remove the failure. [Transport checks](03-transport.md#recover-without-syncing-an-issue) cover both paths.

### When the traveler keeps the displayed dates

The phone still shows March 1–12 and 12–20. The tablet shortened the second stay to March 10–11 while offline. Once both edits are known, the linked move remains unresolved. Compare three actions starting from that same state.

| Action on the phone | Dates on the phone | What the tablet learns |
| --- | --- | --- |
| Save an untouched copy | 1–12 and 12–20 | Nothing. The issue remains open. |
| Dismiss the prompt | 1–12 and 12–20 | Nothing. Only local presentation changes. |
| Explicitly choose “Keep these dates” after reviewing both versions | 1–12 and 12–20 | Apply both stays together and clear this conflict once the decision and its inputs are verified. |

**The choice itself is a change.** On a successful outer save, commit the decision with its own identity, author and time. Identify the revisions reviewed and include the selected date windows as [validation inputs](#what-travels-with-an-edit). Preserve the original revision, author and edit time of every selected field. A comparison of field values alone would miss this decision. Generating fresh date edits could override a change the traveler never saw.

Recheck the competing revisions before accepting the choice. Notify issue observers when it takes effect even if the dates stay the same. Neither of the first two actions creates a commit or queues an upload. A retry of the last action must reuse its commit identity.

## What did the traveler delete?

A traveler explicitly deletes a planned stay on the phone at 09:00. At 10:00 the offline tablet extends that same stay without seeing the deletion. The actions are concurrent because neither device had seen the other's action. **The stay remains deleted**, even though the tablet recorded a later time.

The proposed `.deleteWins` default applies to a deliberate deletion of that object ID committed by an authorized writer. WhereCore identifies what the traveler removed. CloudSyncKit records a tombstone for that identity and resolves the conflict before selecting live fields. Choosing a field from the tablet cannot recreate the stay. If a deletion arrives while the editor is open, a stale Save cannot restore the deleted ID. Recreating the same trip uses a fresh ID.

These are requirements for CloudSyncKit. Today's [manual-day swipe](../2026-11-29-region-selection/06-delete-and-restore-gps.md) can also reset GPS corrections, and [untracking](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L2273-L2285) can affect past reports.

| Action | Required result after sync |
| --- | --- |
| [Delete the stay](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift#L86-L92) | The tombstone for the old ID. A replacement with identical dates and a new ID remains visible. |
| [Delete a manual entry](../2026-11-29-region-selection/06-delete-and-restore-gps.md) | Keep the underlying GPS observations and corrections. Restore to GPS is a separate command. |
| [Make a region non-primary](#how-long-does-a-saved-region-live) | The phone makes France non-primary while the tablet adds Ontario. Past and future visits to France still count, and Ontario stays on the list even after a retry. |

Explicitly deleting an owner removes its owned descendants, including a child created offline before the tablet learned of the deletion. A reference into another branch gives no such authority. Use a synthetic trip that owns accommodations and references a region. Delete the trip on the phone and add an accommodation on the offline tablet. Neither the old trip nor the new accommodation may appear after both changes arrive. The region survives. Repeat after deleting just the last accommodation. The trip and the tablet’s addition must survive.

A missing row or a storage cleanup supplies no evidence that the traveler requested a deletion. A [conditional removal](../../Apple/Shared/CloudSyncKit/ROADMAP.md#when-the-last-accommodation-disappears) depends on whether its condition still holds after merging.

Test both delivery orders, duplicate attempts, restart, and a new reader with only the current records and a verified baseline. Require the same visible result and original deletion identity. Replay both the old delete and edit after recreation. Check that a linked save cannot expose a partial change to a neighbor. Run the [compatibility checks](03-transport.md#compare-the-same-outcomes) before resolving the conflict. The [phase 01 replica](experiment-results.md#two-unresolved-outcomes) held the competing inputs and left the outcome undecided.

## Observe a result across types

[Property observation](#what-should-a-swiftui-control-bind-to) tracks what a control reads on one instance, including changes accepted by its editor. Context observation supplies complete query results, including additions, removals, ordering, linked updates and availability. A series of field callbacks cannot tell the calendar when a two-stay move is complete.

For a read-only list, try one observable screen model that consumes the query and passes immutable values to its rows. Check whether a row needs its own stable observable instance before generating a second read-only form of every model.

A verified download can contain an [unresolved conflict](#when-nobody-responds). The first read and each update must distinguish an empty plan from one that cannot be shown. The proposed `QueryResult` carries the same availability in both paths.

```swift
enum QueryResult<Value> {
    case current(Value)
    case pending(previous: Value, reason: PendingReason)
    case unavailable(PendingReason)
}
```

An authorized previous result can appear as pending. Without one, use `.unavailable`. Preserve the original storage error. The [typed read](#which-errors-can-a-read-throw) carries it in `.source`. A revoked grant invalidates all three results. On a [retained snapshot](#when-does-a-snapshot-advance), `requireCurrent()` means complete at that revision. Onboarding needs a fresh root read and must recheck the opening before using it.

In [the planning sketch](WhereModel.swift#L192-L215), a function reads the stays and Home in a single snapshot. The [proposed query](#one-query-for-three-uses) must preserve this guarantee for [both planning readers](#what-can-a-display-change). Subscription provides its own first result. A separate read followed by subscription could miss a commit between them.

Include inserts and removals that change query membership. Reevaluate affected queries on a commit or a durable change in availability, including a new or cleared issue. An availability change can require a refresh even when no value changed. Keep it distinct from a successful save and preserve separate local and external write origins for [Where’s reconciliation](../../Apple/Apps/Where/WhereCore/README.md#persistence--writes).

For observations directly on the editor, reevaluate affected queries on live edits and resets too. Use the same [unsaved inputs](#what-does-the-child-read-before-save) as a fresh read. An [editable projection](#which-projection-should-the-caller-request) can be current even while the dates are invalid. The ordinary projection needs to [report the error and recover](#which-errors-can-a-read-throw). For its [reader](#when-does-the-reader-advance), deliver the last valid view with its current availability. Keep unsaved input out of root notifications and persisted derivations.

A slow observer may skip superseded snapshots if it catches up to a complete one. In a [mounted calendar](04-where.md#prove-one-workflow-before-moving-the-rest), hold a pending result long enough to check that the warning appears and clears even if the dates stay the same.

After the first sync, use typed references and declared requirements where Where needs them. A missing required member or dependency keeps a commit staged. Report what is pending, retain the last safe result when permitted and allow unrelated complete work. If a query has no safe result, report it as unavailable. Genuinely incompatible active data still triggers the existing lockout. An optional profile can arrive later without suppressing a valid GPS sample. Missing, explicitly cleared and deleted are distinct states.

**What if the trip is still unknown?** A returning tablet sees that a new batch exists, but the verified information so far fits either a GPS fix or a move between stays. There is no basis for marking this particular trip pending yet. [Q-09](README.md#q-09) asks whether to show the last complete view with a general download notice or pause reports that depend on the missing information. [The phone’s upload status](README.md#q-15) answers a different question.

**Once the tablet can identify the move**, it can warn about these stays. In this illustrative delivery, the returning tablet has a complete copy with both dates set to March 10. The new phone is downloading the account for the first time.

| Received so far | Returning tablet | New phone |
| --- | --- | --- |
| Move identified, one required part missing | 10 / 10, update pending | Waiting for history |
| Restart, still missing the second | 10 / 10, update pending | Waiting for history |
| Both changes and dependencies verified, older GPS history still downloading on the phone | **12 / 12** | Waiting for history |
| [Full history verified and installed](03-transport.md#verify-the-first-download) on the phone | **12 / 12** | **12 / 12** |

An import context stages incoming fragments durably across downloads and restarts. Resolve dependencies, apply the declared policies and validate the complete result before committing it to the root in one atomic transaction, just like a local save. Preserve the original identities and external origin. Replaying a download cannot create a fresh local edit or echo an upload. Keep network waits outside the storage transaction.

A later complete [move to the 14th](01-replay.md#which-states-can-a-reader-see) may let the calendar skip displaying 12 / 12. Keep recovering any missing child of a [retained tree](03-transport.md#what-must-the-receiver-know). The later move alone cannot acknowledge that tree. A timeout cannot justify publishing 12 / 10. Receiving both pieces alone cannot establish a fresh reader's baseline.

## How can a caller follow publication?

A traveler saves the move to March 12 offline. The calendar can show it and the editor can close as soon as the [local transaction](#save-current-values-and-pending-work-together) succeeds. **Publication** happens when the shared history accepts that exact save. The phone may learn of it much later. The tablet might still be offline, or a later edit might already have moved the day again.

[TripEditor.save()](WhereModel.swift#L322-L326) returns the durable outer commit when it makes one. A [sheet commit](WhereModel.swift#L308-L315) can still be undone and has no independent publication. A device-only save has none either. A no-op returns no commit.

For a synced outer save, `commit.publication` describes a query. The caller can keep this small reference independently of the immutable tree. It identifies the account, generation, history and exact outer commit ID. It grants no access. CloudSyncKit checks those identities against the authorized root before answering.

These are separate uses of the authorized root in WhereCore. The spelling is illustrative. A screen can follow the move or a caller can wait for it once. Neither is part of saving the form.

```swift
func followMove(_ commit: Commit) async throws {
    guard let publication = commit.publication else { return }
    for try await status in root.observe(publication) {
        showMoveStatus(status)
    }
}

func waitForMove(_ commit: Commit) async throws {
    try await root.waitForPublication(of: commit)
}

func waitForOutstandingSaves() async throws {
    try await root.waitForPendingPublications()
}

func followStore() async throws {
    for try await status in root.syncStatus {
        showSyncStatus(status)
    }
}
```

The single wait requires a publishable commit. Reject an ineligible target. For the [standalone edit](WhereModel.swift#L236-L245), preserve the refreshed snapshot and let a caller request the corresponding commit from that same save. Looking up the latest commit afterward could return a GPS fix.

**Which saves count?** Count queued outer commits without verified acceptance, including saves from other processes sharing the store. [Q-17](README.md#q-17) asks how to coordinate writers across processes. Capture those IDs once in a consistent read at the start of the pending wait. An empty set succeeds immediately. Later saves never extend this wait. Live status uses the same rule for pending uploads and keeps following the whole store, including new saves and downloads.

In this separate example the phone saves the move and then a GPS fix. Start both waits, then record two more fixes. Verify [publication in the writer’s save order](README.md#q-16). Confirming the move can finish one wait while the other still has work.

| Evidence on this phone | Wait for the move | Wait for the move and first fix | Store uploads still pending |
| --- | --- | --- | --- |
| Wait begins | Waiting | Waiting for both | Move and fix 1 |
| Two more fixes saved | Waiting | Waiting for both | Move and fixes 1–3 |
| Move confirmed | **Done** | Waiting for fix 1 | Fixes 1–3 |
| First fix also confirmed | Done | **Done** | Fixes 2 and 3 |

Read [the verified IDs](03-transport.md#which-commits-were-published) and the pending queue together. Subscribe without a gap so a confirmation just before registration is visible immediately. Canceling a wait stops only that caller. Keep the queued save and any other observers.

Bind each observation and wait to the opening that authorized it. Recheck access before delivering a result. If the opening retires, end outstanding calls without success. An empty replacement queue cannot confirm an old save.

After a restart, the caller can submit the retained query to a fresh root for the same history, even after compaction has retired the tree. [Test these outcomes](03-transport.md#check-publication-while-recording-continues) for a matching reference.

- A verified published ID confirms the save, even if cleanup has yet to remove the stored retry bytes.
- While the original save is queued without proof, report it as pending. A lost reply is one example.
- If the save is neither queued nor known to be published, report that its status is unavailable. End the wait without success. A verified discard is one such case. Missing evidence alone cannot prove the service rejected a save.

## When is a saved calculation current?

A tablet receives a [completed flight before the GPS fixes](https://github.com/kyleve/Stuff/blob/3ae01dbab1d501bd032d7c73fee9fade2ad9d50b/Plans/2026-12-25-where-visit-flight-evidence/02-visit-presence.md#when-a-flight-syncs-before-its-fixes) that explain it. Keep the row. The tablet cannot use the row alone to decide that a visit happened after landing. A later contradictory fix can reopen the question.

Persist derived results as ordinary synced models. They use the same identities, validation, commits and transport as other records. WhereCore declares the calculation, the output it owns and when to run it. A device can reuse a saved answer only when it agrees with calculating from the current inputs. Neither the newest row nor a union of two devices’ computed links establishes that. Keep deliberate corrections and resets as source records.

**Invalidation is synchronous.** Publish a local save or a complete import together with its effect on every dependent result, including indirect dependents. A fresh root read immediately after commit must be safe even if no observer ran. An earlier snapshot can still show a result valid for its inputs. Never use that result to certify a newer revision. A draft can preview a different answer without certifying or uploading it. This guarantee does not require writing a stale flag to every affected row.

Suppose a traveler corrects a point from California to Nevada. Hold all observer callbacks. Compare updating the daily result for that one point during the save (`.inCommit`) or later (`.afterCommit`).

| Rebuild timing | Read immediately after the correction commits |
| --- | --- |
| During save | Nevada. The correction and validated result became visible together. |
| After save | Nevada if recalculated on read. Otherwise show California as [pending](#observe-a-result-across-types) if permitted, or report the result as unavailable. |

Now let a calculation started before the correction finish. Recheck the admitted copy, input revisions and rules at publication. The late result must never make California current again. A retry that finds an equivalent verified result needs no write. Importing that result alone must not start a round of reciprocal saves.

[Q-14](README.md#q-14) asks what local evidence can make these checks inexpensive. Test a restart before the notification arrives, a missing history range and a replaced copy. If evidence is incomplete, recompute from source or surface the gap. An absent saved match is different from a [verified miss](https://github.com/kyleve/Stuff/blob/782de29bc318a487dfcc1389eacd036c27bc23b8/Plans/2026-12-25-where-derived-presence/03-gps-region-attribution.md#what-a-match-means). Compare each answer with a fresh calculation, including [a correction that leaves both displayed days unchanged](04-where.md#when-other-hides-a-changed-visit).

## Compare local stores

[Q-12](README.md#q-12) asks which implementation is simplest to maintain while meeting Where’s performance needs. Compare **local-only SwiftData** and **direct SQLite** behind the same Where code. Each uses its own disposable file with the same verified synthetic history. Simulate a returning device offline. Keep CloudSyncKit’s export queue active, with automatic mirroring and live CloudKit traffic off.

Start with the [two stays](#one-save-two-stays) and an empty queue. Change France to Spain, accept the March 12 move and save offline. Interrupt the process around the commit, reopen the file and compare the planning query with the export queue.

| Stop the process | Trip after restart | Pending exports |
| --- | --- | --- |
| Before commit | France, both dates March 10 | None |
| After commit, before Save returns | Spain, both dates March 12 | One save with Spain and both date changes |
| After Undo, then a successful Save | Spain, both dates March 10 | One save with Spain alone |

An interruption with an unknown outcome permits either of the first two complete rows. Once Save reports success, the committed result must survive. Mixing the trip from one row with the queue from another fails the comparison.

**What does a retained snapshot cost?** Keep two readers on S42 through a linked move, more imports and local cleanup. Read the second stay for the first time after the move. Require March 10 on S42 and March 12 on a fresh view. Release one reader and repeat. Hold the final read in flight while releasing the other handle. Measure write progress, disk growth including sidecars, memory and reclamation before and after that read finishes. Repeat with a reader open for hours and verify cleanup after process exit.

SQLite in WAL mode provides [a consistent read transaction](https://www.sqlite.org/isolation.html). A [long reader can delay checkpointing](https://www.sqlite.org/wal.html#concurrency). In a disposable SQLite 3.54.0 database, two readers saw March 10 after one linked move and 100 separate inserts. A fresh read saw March 12. With automatic checkpoints disabled, a passive checkpoint copied 0 of 101 frames while either old reader remained. The same command copied all 101 after the last reader finished.

That small check illustrates the cost of holding a read transaction across a prompt. Compare other ways to keep older local versions available. Neither candidate can assume the needed CloudKit commits will still be downloadable.

**Does a one-day query read five years of corrections?** Given even one sample ID, [Where’s current lookup](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1442-L1459) loads every correction in the current generation before filtering. A short result can hide a full scan.

Hold one day’s samples fixed, including a correction made months later. Add unrelated samples and corrections up to [five years of history](#measure-local-costs). Compare the [composed query](#can-one-query-supply-the-ids-for-another) with a full scan, including the empty window and conflicting correction cases. For the timed query, record how many rows each store examines or materializes, or use a query trace to show how it finds the records. Report any limits on that evidence.

| Compare like for like | Evidence to collect for each candidate |
| --- | --- |
| Correctness | Check [atomic saves and retry](#save-current-values-and-pending-work-together), [observation](#observe-a-result-across-types) and the competing writers in [the restart checks](#refinement-and-resume-point). A missing edit disqualifies a faster result. |
| Maintenance | Trace [adding a stay color](04-where.md#prove-one-workflow-before-moving-the-rest) through mapping, indexes, migration and observation. Record what the framework handles and which invariants CloudSyncKit has to enforce itself. |
| Cost | Use the same inputs, device, build and durability requirements. Compare [read, save and refresh times](#measure-local-costs), memory and disk use, including the pending export. |

Prefer the simpler implementation that meets the agreed behavior and cost targets. If neither qualifies, keep the failing case and revisit the design. This comparison needs no public storage protocol or commitment to ship both implementations.

[Periscope’s journal benchmark](../../Apple/Shared/Periscope/Prototypes/JournalBenchmark/README.md#candidates) shows how to interrupt a process and check a fresh open. Its append timings cannot predict the cost of a linked edit in Where.

## Save current values and pending work together

For a nonempty outer save of synced changes, persist the [immutable commit](03-transport.md#send-one-outer-commit), its pending export and the updated indexed values, revisions and tombstones in one transaction. A crash must leave either the previous state or all three together. Notify root readers once after success, even offline. Keep incomplete imports staged across restart. Apply verified updates together without echoing them back.

Hold the upload of a move across two stays. Save a [raw GPS sample](WhereModel.swift#L367-L375) in a separate transaction and restart. Both the sample and its pending export must be durable before any reply about the move. Never hold the local writer open while waiting for CloudKit.

The [initial Account tree](#who-owns-a-stay) already includes `GPSRecording`. The recording device is registered and the sample needs no dates from the move. Even so, [publication waits](README.md#q-16). In a separate run, register the phone with its [required settings](WhereModel.swift#L353-L364). Hold that upload, then change the phone’s recording preference in a second save. The preference depends on the first save. Recover both queues in save order without asking the model to classify the dependency.

Record the writer’s order in the local save transaction. Use the order of durable outer saves intended for sync. Exclude child commits, failed saves, local-only edits and replay of remote commits. Here the phone and tablet are separate writers. [Q-17](README.md#q-17) must establish how the app and extension order saves to the same store, even when a notification is lost. Never use edit times, notification order or upload completion to reconstruct it.

The context reads indexed domain objects. For each pending export, serialize the saved tree once, excluding device-only fields. Persist the exact [manifest and part bytes](03-transport.md#verify-the-published-manifest) before the first upload. Retry from those bytes across restarts, encoder updates and changes to batch membership. A new publication attempt can use a different head revision without changing the document. A receiver stages incomplete inputs privately and updates its local indexes only after verifying and merging the save.

Keep the bytes until [publication is confirmed](03-transport.md#which-commits-were-published), including when the reply was lost. A required [migration of an unaccepted edit](03-transport.md#the-same-edit-on-either-side-of-an-upgrade) prepares a separate immutable representation under the same commit ID. Preserve the ordinary [account and replacement rules](README.md#leaving-an-icloud-account). Clearing a confirmed export releases its retry storage only. The tree remains subject to [checkpoint coverage](03-transport.md#retire-a-whole-commit-tree).

Save Spain and the linked dates offline, then change Spain to Italy in another save. Restart before sending either. The calendar must read Italy directly from the current values. Inspect the queue and require the two original trees in order. Reconstructing the first payload from today's rows could send Italy under Spain's identity.

Interrupt batching those two commits, restart with an encoder that would produce different bytes and retry them separately. Compare each manifest and all its parts byte for byte with the original export. Confirm Spain while Italy is still pending. Only Spain leaves the export queue. Both trees remain intact until retirement. Rebuild indexes and reopen the store. Ordinary reads must work without replaying the entire history.

Replay both [identical drafts](#what-the-commit-tree-preserves) with and without rollback. Check both the action ID and the sheet ID across a retried sheet save, the parent’s independent edits, both dates at every observation and one atomic root publication for a nonempty save. Retry the original sheet save after rolling it back while the parent is still open. The late retry must not reinsert the child. A canceled parent or a fully reverted draft must leave no export. Verify that a failed outer save preserves the pending tree for a safe retry.

Check two ways that keeping a tree could change the result by accident.

- **Reversion.** Let the sheet choose Spain and move both dates. Change Spain back to France in the parent before saving. The dates survive, but the region is unchanged from the outer baseline. Give a disconnected tablet an earlier edit to Italy. Require Italy and 12 / 12 after merge. Emitting a newer France would lose Italy.
- **Equal times.** Repeat [the two competing moves](01-replay.md#when-two-moves-tie) as child commits. Give the enclosing commits IDs that sort in the opposite order to the children. The same original move must win both endpoints, regardless of how each editor wrapped it.

### One stay still uses the import

Import 10,000 synthetic stays in one outer commit with children. Replace the editable values of 9,999 stays in later commits. Reopen the store before and after [retiring the import](03-transport.md#retire-a-whole-commit-tree). Before retirement, check the whole original tree, including the superseded children. Afterward, remove access to the original tree and verify all 10,000 current stays. The untouched stay must still have its original field revisions, authors and times. Measure retained bytes and reopen time at both points. Reconsider partial pruning only if a measured problem warrants it.

### Measure local costs

Measure temporary export bytes for a single GPS sample and a large offline import. Report the manifest, payload, any additional copies and peak disk use before confirmation. After confirmation distinguish released retry storage from the retained commit tree.

Track [published commit IDs](03-transport.md#which-commits-were-published) separately from the author's observed history. After the trees retire, compare four consecutive saves from one writer with one save from each of four writers. Measure bytes and lookup time after reopening, appending to one writer’s history and replacing expired copies. Include retired writers. Check that a retry finds its original ID even when no field still uses it.

Encode the same saves twice. Share [one vector per outer commit](#what-each-revision-tells-us) in one run and repeat the writer counters on each edit as in the [phase 01 replica](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncReplica.swift#L57-L72) in the other. Keep the logical evidence and save boundaries identical. Include one GPS sample per save as well as a large import. Vary writer count, fields per save and how many edits used a different starting revision. Report bytes for shared history and additional evidence separately. Measure reading one object after the original tree retires.

Repeat [01's measurements](01-replay.md#what-grows-with-each-save) with the [offline setup above](#compare-local-stores). [TemporaryHistoryStore](../../Apple/Apps/Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift#L150-L179) shows how to isolate the SwiftData file. Measure each database and its sidecars at the same lifecycle point. Report cold open, linked reads, durable save latency, observation delay, memory and disk growth. Include five years of synthetic hourly GPS samples and repeated corrections. Store immutable samples and attachment bytes once where possible.

## Replace an expired copy

An ordinary refresh can fetch a new checkpoint while the tablet still has a queued edit. Interrupt that refresh, reopen the file and verify the edit, its original observed values and any unresolved import survive until reconciliation. A newer checkpoint alone gives no permission to clear the queue. When [compaction interrupts a download](03-transport.md#when-a-download-outlives-its-commit), keep the old partial import separate from the pending export. Discard the obsolete fragments only after the verified replacement is durable. Ignore a late fragment after restart.

Now suppose the service [confirms it can no longer merge from the tablet's last synced state](03-transport.md#test-a-forced-resync). The tablet can abandon that copy’s pending changes intended for sync when installing a verified replacement for the same account and history. Discarding a pending upload creates no deletion to send to other devices.

Preserve this installation’s effective recording choice across replacement. A [local Off](04-where.md#should-recording-preferences-sync) must still block recording if an expired upload leaves On in the verified download. Reverse the choices. With local On and published Off, resume once admitted if permission and eligibility still hold.

Check both outcomes after restart. Retaining the local choice creates no new save and cannot revive the expired upload. If the traveler in the first example later signs out while the published preference is still On, the [return rule](04-where.md#should-recording-preferences-sync) applies.

If [`@Local` fields](../../Apple/Shared/CloudSyncKit/ROADMAP.md#what-survives-a-forced-resync) are adopted, keep saved local values for the same account, history and logical object on this installation. Test a single save that changed both a shared color and local zoom. After verified replacement, require the published color and this installation’s zoom together, including after restart. Restoring zoom must create no upload or shared revision. Never restore the expired upload or attach local values to a different object with matching contents.

Interrupt the replacement on either side of the local transaction. After restart, require either the intact old copy with expired uploads blocked or the complete replacement. A stale editor, upload or callback must neither restore abandoned edits nor clear a new save. Never replay work into a different account or reset history.

An [unsupported experimental development copy](04-where.md#replacing-an-experimental-development-build) can use this replacement path even if it synced this morning and the service still supports its starting state. Establish that the store came from an unshipped development model before opening it or draining its queue. A build number change, a failed open or an unknown schema alone cannot grant permission to discard data. A compatible copy keeps its queue. Test two different PR models bearing the same proposed revision number.

Keep `.resyncRequired` across restart while a fresh download is needed. Stay locked with Retry while offline or while [an upload is uncertain](03-transport.md#test-a-development-replacement). Preserve device-only consent and account and version checks. Install the replacement and retire the old queue together only after [verifying the download](03-transport.md#verify-the-first-download). This local replacement sends no tombstones and never resets the shared history.

### Notify the app about discarded saves

Let the consumer register an optional callback on the [store](#check-access-before-editing) before recovery starts. When forced resync after confirmed expiry discards unpublished saves, send one local summary after the verified replacement is durable and admitted. The editor that made those saves may already be gone. Recovery proceeds even if nobody listens.

**Proposed payload.** Report why the saves were discarded, the number of distinct outer saves and the affected [model types](#describe-the-sync-model). For example, a sheet moves the shared day of two stays and the editor saves once. The summary reports one unpublished save affecting `PlannedStay`. Count only the [discarded synced changes](03-transport.md#test-a-forced-resync). Exclude drafts, unchanged validation inputs and preserved local fields. Keep trip values, coordinates, object IDs and queue internals out of the summary.

**Proposed delivery.** Prepare the summary before retiring the queue. After installation, check that the replacement session still has access and dispatch outside the transaction. Drop a delayed callback on a switch, even if the original account returns. A crash before installation must produce no callback. If the process exits after installation, the consumer can miss the callback. Keep no durable notification queue or copies of the edits for this purpose.

## Decisions and revisions

- December 20–21 · The [shared decisions](README.md#shared-decisions) on nested commits, validation and evidence set the behavior. The disk layout, macros and Swift spelling are still candidates.
- December 26 · [Q-09](README.md#q-09) compares explicit registration with ownership traversal and explicit reads with scoped access. The revised example ties each move to one preview so the caller cannot change its date after confirmation. A retained editor keeps the parent draft through a declined sheet.
- December 27 · The owner chose to [design the caller API first](#design-the-public-api-first). [Q-12](README.md#q-12) reopens the assumption that the first local store will use SwiftData.
- December 27 · [Q-09](README.md#q-09) records the owner’s choice of a shared query and restricted inputs. [Q-14](README.md#q-14) tracks the evidence needed to reuse a saved result.
- December 27 · [Q-09](README.md#q-09) separates [private edits from staged changes](#when-does-the-editor-see-spain). The earlier sketch left the original values with the context. Carrying them in the draft lets the caller edit the version on screen without registering every copy.
- December 27 · The owner chose [stable snapshots and deferred relationships](#when-does-a-snapshot-advance) in [Q-09](README.md#q-09). This extends the earlier single-read guarantee across a reader’s lifetime. [Q-12](README.md#q-12) compares how each store can release old versions automatically.
- December 27 · Under [Q-09](README.md#q-09), the owner chose [comparison in the editor](#which-fields-should-the-editor-compare) and keeping each field’s original value. This supersedes the proposal to drop an edit as soon as its value returns to the original. Retry handling still needs review.
- December 27 · The owner confirmed that [an equal assignment](#when-does-an-assignment-create-an-edit) to an `Equatable` field is a no-op. Compare against this draft’s current field value. Requiring `Equatable` and using [local field edit IDs](#how-can-the-editor-recognize-a-retry) remain proposals.
- December 27 · Under [Q-09](README.md#q-09), the owner chose [generated observable instances](#what-should-a-swiftui-control-bind-to) that [follow their parent after a successful merge](#how-does-a-sheet-update-the-parent-form). This keeps the form consistent with the staged trip while protecting unsubmitted input. The Swift spelling and how to track accepted edits remain open.
- December 27 · The owner confirmed [reset on forms and editable copies](#what-does-reset-restore) under [Q-09](README.md#q-09). A traveler can discard private input without reversing a sheet they already accepted.
- December 27 · Under [Q-09](README.md#q-09), the owner chose [one live object per context](#what-should-a-swiftui-control-bind-to). This replaces the proposal to give each form in one editor a separate instance. Child contexts already provide independent Save and Cancel.
- December 27 · The owner confirmed that [fresh queries include unsaved input](#what-does-the-child-read-before-save) so a control and a filter in the same editor agree. Every commit still requires validation.
- December 27 · Under [Q-09](README.md#q-09) the owner chose [explicit editable projections](#which-projection-should-the-caller-request). An ordinary query must continue to promise valid objects. Try the owner’s suggested `Editable` in place of `Draft`, a distinct `Live` name for the shared instance and [typed errors per projection](#which-errors-can-a-read-throw). The names and error handling remain proposals.
- December 27 · The owner chose [first invalid match](#which-errors-can-a-read-throw) for ordinary reads. Editors can check every editable value when they need the whole list of errors.
- December 27 · The owner wants [readers for both the root and editors](#what-can-a-display-change) and suggested advancing only on valid input. [Q-09](README.md#q-09) confirms that a sheet can [open on valid private input](#where-does-a-new-editor-save). Keep passive displays on the smaller planning interface.
- December 27 · [Q-09](README.md#q-09) requires [fresh confirmation](#what-if-the-prompt-is-out-of-date) after a relevant edit. Use two trailing closures for Confirm. A review includes a replacement when the editor can prepare it safely.
- December 27 · Under [Q-15](README.md#q-15), the owner chose [three ways to follow publication](#how-can-a-caller-follow-publication). The editor now hands the caller its outer commit so recording cannot obscure which save to follow.

## Refinement and resume point

**Next design review.** Review the [field constraint](#when-does-an-assignment-create-an-edit), [retry identity](#how-can-the-editor-recognize-a-retry) and [read-only rows](#observe-a-result-across-types). Walk [an editor with a pending sheet](#advance-an-editor-with-work-in-progress) through refresh, Undo and cancellation. Decide what a caller must pass to a model method. Try [the sample and correction queries](#can-one-query-supply-the-ids-for-another) in all three roles. Check the [lifetime declaration](#how-long-does-a-saved-region-live) against a direct delete and a bulk replacement. Compare [the two registration paths](#describe-the-sync-model). Check how the [standalone save](#how-can-a-caller-follow-publication) can expose its commit alongside the refreshed snapshot. No library work has started.

**Before implementation.** Resolve the API choices that affect the first editor and identify what must survive a save under [Q-06](README.md#q-06). The three completed experiments supply test cases. None demonstrates durability. Agree on the expected results and useful latency and resource targets for [Q-12](README.md#q-12) before measuring either candidate.

Compare the same files after three interruptions. Reopen with [a stalled upload](#save-current-values-and-pending-work-together) followed by an independent GPS save. Miss [the share extension’s notification](README.md#q-17) after it commits. Upgrade the app with [an unfamiliar field already stored](README.md#q-19) and no incoming changes. Check what each store can recover locally and what it needs from the service.

| Story and requirements | Evidence for refinement |
| --- | --- |
| US-01 · R-02, R-05 | Repeat the [positive replay](experiment-results.md#why-a-valid-save-can-get-stuck) and [both stalls](experiment-results.md#when-every-edit-has-arrived). Measure local cost as the number of neighbors and concurrent writers grows. |
| US-02 · R-01, R-03, R-08 | Check [both ways to start editing](04-where.md#prove-one-workflow-before-moving-the-rest) and a second edit. Compare [all three projections](04-where.md#query-a-trip-while-editing) during a date error and after correction. Validate, undo, cancel and retry in nested contexts. Race a subscription with a commit. Reopen the file with an [unanswered issue](#when-nobody-responds) and no active UI. |
| US-03 · R-04–06 | Interrupt check-in, account cleanup and [replacement](#replace-an-expired-copy). Compare pending edits, exact retry bytes, authority and recording preference after restart. |
| US-04 · R-01, R-09–10 | Check that both candidates leave the [Where API](#design-the-public-api-first) unchanged. Check that changing departure leaves a [region-only observer](#what-should-a-swiftui-control-bind-to) alone. Test the [query changes](#which-changes-matter), reject cycles and undeclared reads, and require diagnostics for missing policies. Rehearse an interrupted [migration](#migrate-ordinary-domain-objects) and compare incremental validation with a full pass. |

Attempt [#738’s competing save](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift#L126-L164) on disk. A v6 writer prepares to delete a row. Try to commit a v7 change between the v6 writer’s final check and its delete. A pre-save check alone lost the v7 change in #738. A store may safely serialize the writes or reject a competing transaction. Record which writes actually committed.

Also commit the v7 change first, then attempt the stale v6 delete. Whenever v7 commits first, reopen the file and require its payload and version requirement to survive together. The v6 reader must refuse incompatible data. Retrying the stale delete must still leave the v7 change intact.

Before choosing the local file format, revisit [Q-11](README.md#q-11). Can a device migrate its indexes and reopen an interrupted transfer with the original bytes intact?

Revisit [Q-07](README.md#q-07) at the attachment measurement. [Q-03](README.md#q-03) and [Q-04](README.md#q-04) still gate real transport and admission. They need no live account to compare local candidates.

When adding the library, follow the [target contract](../../.agents/references/targets.md#targets) and [module documentation rules](../../.agents/references/repository-docs.md). Keep declarations in `Apple/Shared/CloudSyncKit`, register the library in `Package.swift` and ordinary tests in `Tests/Project.swift` and `TestSuites.swift`. Decide the macro implementation and physical store after measuring. No app rollout here.

[US-01–04 · R-01–06, R-08–10](README.md#requirements) · [X-01–04](README.md#exclusions)
