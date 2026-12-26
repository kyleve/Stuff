# 01. Capture sync attempts and local changes

**Status** `ready`. This phase supplies the observations needed for US-01 and US-02. It covers R-01 and R-02 in the [overview](README.md).

## Summary

A saved edit and a successful iCloud upload are different events, and a late result can belong to an earlier account.

1. **Show each matching CloudKit attempt in Developer Logs, including failures before a retry.**
2. **Report local changes separately by record type and operation.** A transfer alone cannot prove which edits arrived.

## What a single edit should reveal

Start with a disposable database on a phone running a signed Development build configured for iCloud. Edit one manual day. By the end of this phase we should be able to open the ordinary Logs screen and find both the local edit and any upload attempt that CloudKit reported.

There are two independent questions to answer. Which CloudKit operations belong to this copy of Where? What changed in the local database while we were watching?

## How do we know an event belongs to Where?

The [observer in #723](https://github.com/kyleve/Stuff/blob/add3d87476145008d3aec11fd218b8f53efb38f3/Where/WhereCore/Sources/Persistence/CloudKitImportReadiness.swift) matches the event’s store identifier to the open SwiftData store. It also rejects attempts that started before this opening. Reopening the same file can reuse the identifier.

Consider an account switch. An import for the old account could finish after Where opens a store for the new account. If we display the last successful import we heard about, the new account could look healthy before it has downloaded anything.

### Verify the match on a device

Use the [Settings device check](03-settings-sync-status.md#resume-point) or the onboarding trial if it already documents the match. Otherwise capture a real event and compare its store identifier and start time with the open store and its opening time. Record the OS, build and result. [Onboarding plan](https://github.com/kyleve/Stuff/pull/627) · [Apple event properties](https://developer.apple.com/documentation/coredata/nspersistentcloudkitcontainer/event)

Try the same check with a different store. Then replace the first store and deliver a late completion from its previous opening. Both cases should leave the current store’s status alone. Repeat across relaunch to see which observations we can still identify. Share the result with the onboarding work.

If we can’t establish the match, record what failed and leave Where’s CloudKit activity unavailable. We can still count local changes and exercise the viewer with synthetic events. Claims about a particular store, including its first import, must wait for reliable evidence.

### Keep watching while the store is open

If a retry succeeds before we open Logs, reading the latest Settings value would hide the first failure. Record each matched start and completion as the observer receives it. Keep the existing rules for choosing the latest transfer in Settings and remembering a successful import for onboarding.

The observer currently ignores CloudKit setup events. Include them in the Development timeline only when they pass the same store and time checks. A setup event must never advance onboarding or appear as a download or upload in Settings.

Tie ongoing observation to the lifetime of the store Where opens at launch. Opening the viewer should read the observations already available. Closing it should leave collection running. Reuse the open store throughout. Demo data, a local-only store and a store Where refuses to open cannot produce a successful iCloud status for this session. [Launch and store setup](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift)

## What happened during each CloudKit attempt?

Apple distinguishes setup, import and export. Keep the operation type and original start time. For the same opening of the store, the event ID tells us which notifications refer to the same attempt.

| What Where sees | What to record |
| --- | --- |
| A start with no end yet | The operation was in progress when we last saw it. Its outcome is unknown. |
| A completion, even if we missed the start notification | Use the event’s outcome, original end time and duration when available. For a failure, include a safe category and code. Apply the existing privacy classification to error details. |
| The same transition twice | Keep one copy. Replaying an old start must preserve an outcome we already know. |
| A later retry | Keep it as a separate attempt so the earlier failure remains visible. |

An onboarding timeout only tells us how long Where waited. CloudKit can finish later. Preserve both observations if that happens.

## What changed on this phone?

One notification can cover several saves. SwiftData’s transaction history tells us what each save changed. Where already reads this history to decide whether a change came from another writer and the app needs to refresh. The code that makes that decision is the history classifier in `StoreRemoteChangeSource.swift`. [History classifier](../../Where/WhereCore/Sources/Persistence/StoreRemoteChangeSource.swift)

Extend that read to produce one summary for each batch of transactions it examines. For example, suppose Where updates a manual day twice and another process adds a region before the reader wakes. The summary should cover the original transaction times and show both rows.

| Writer | Record kind | Inserts | Updates | Deletes |
| --- | --- | ---: | ---: | ---: |
| This store instance | Manual day | 0 | 2 | 0 |
| Other or unknown | Region | 1 | 0 | 0 |

Use the SwiftData transaction author to identify this store’s own writes. The [device IDs in a backup](../../Where/WhereCore/BACKUP_FORMAT.md#version-9-contents) tell us which phone recorded a visit and which phone corrected it. A correction made on A can arrive in a transaction written on B.

“Other or unknown” covers both CloudKit imports and writes from other processes on this phone. The author alone can’t tell us which happened.

Each history change carries a persistent identifier with an entity name. Use it to classify inserts, updates and deletes without loading record contents. This also works for a deleted row. Give familiar kinds stable labels and group unfamiliar kinds under “other”. [SwiftData history operations](https://developer.apple.com/documentation/swiftdata/historychange)

### Keep the app’s refresh behavior intact

The classifier remembers the last transaction it examined. Continue to use that position and the existing decision about whether to refresh. A second reader advancing the position independently could cause the app to skip a change.

Two failures have different consequences.

- If reading history fails, Where already refreshes conservatively in case it missed an external write. Keep that behavior and report counts as unavailable. Label an incomplete read so partial counts cannot look complete.
- If history was read successfully and only the diagnostic summary or log write fails, preserve the original position and refresh decision. In particular, logging a save by this store should never trigger an extra refresh.

Keep the log database outside this observation. Writing an entry to the log must never feed another entry back into it. [How Where refreshes after external changes](../../Where/WhereCore/Sources/Persistence/RemoteDataChangeReconciler.swift)

## Where the observations go

Publish two typed Where log events, one for CloudKit activity and one for local history summaries. Periscope groups events by named scopes. Put both under a common Where sync scope, linking an existing owner’s scope where needed. That lets the standard viewer find both with one query. [WhereLog](../../Where/WhereCore/Sources/Logging/WhereLog.swift) · [Logging contract](../../Where/Guidance/logging.md)

Enable this phase’s extra observation, counting and logging only for the intended Development diagnostics configuration. Keep the code that identifies a store and interprets a CloudKit event usable on its own. Settings needs those results on shipping builds even when detailed logging is off. [Settings plan](03-settings-sync-status.md)

Use Periscope’s existing on-device storage, retention and forwarding rules. Limit the new fields to the operation, timing, outcome, model labels, counts, writer category and classified diagnostics needed here. Omit coordinates, notes, record contents and arbitrary error metadata. [Where’s log setup](../../Where/WhereUI/Sources/Model/WhereScope.swift) · [Retention](../../Where/WhereUI/Sources/Launch/LogHistoryPruner.swift) · [Field permissions](../../Shared/Periscope/PeriscopeCore/AGENTS.md)

### Explain gaps in the timeline

Suppose an import finishes while the app is launching. We might see the CloudKit event before Periscope can save it. We might also start reading history after the imported changes have already landed. The history reader starts at the newest existing transaction.

Track which interval each source can account for. If the app restarts, replaces a store, prunes old logs or never opens its log database, make those limits visible. Only recover an earlier event if we can verify it belongs to the same opening of the store. A gap means the count is unknown. A zero requires an actual observation. [First-import question](README.md#design-decisions)

## How we’ll verify it

### Repeatable tests

Use an isolated log system and supply events directly so the tests can exercise failures on demand. Extend the existing [store change tests](../../Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift) and [launch tests](../../Where/WhereUI/Tests/WhereLaunchTests.swift) alongside tests for the two typed events.

- **Attempts.** Send a matched setup event and verify that only the log records it. Supply duplicate starts and completions, a completion alone, an unfinished attempt and a failure followed by a successful retry. Check the logged phases and times against the input. Each transition should appear once. Restart during an attempt, then switch accounts with an event still outstanding. The old event must never complete the new store’s attempt.
- **Counts.** Reproduce the mixed batch above, add a deletion and deliver a single notification for the saves. Compare the counts with the scripted operations. A write from a second store sharing the database can appear without a CloudKit event. Conversely, an import can succeed with no observed local changes. Fail the next history read and verify that the import still appears and the missing counts are clear.
- **Failures in diagnostics.** Fail the summary for a batch written entirely by this store, then commit an external change. Only the second batch should trigger a refresh. Verify that a missing or failing log destination cannot delay data writes or readiness, and that Periscope’s own writes never trigger the Where observer.

Run the affected suites with `./test`. If launch wiring changes, also run `./test --architecture-only`.

### Trial on two signed phones

Edit a known test day on A. Look for A’s export, B’s import and B’s local change summary in the ordinary viewer. Open that day on B to check the value itself. Record the OS and build on each phone, what we saw and any gaps. Going offline may simply delay an attempt, so rely on the repeatable tests for a definite failure.

## Resume point

The observer is in place. The event log and record counts are still pending. Start with the [device check](#verify-the-match-on-a-device) and the mixed batch above. Once we can read both kinds of event in Logs, use them to refine the [viewer and export](02-focus-and-export.md).
