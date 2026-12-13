# Check iCloud sync in Settings and inspect activity in Developer Logs

Imagine correcting Friday’s entry from New York to Ontario on one phone. A few minutes later the other phone still shows New York. Did the first phone upload anything? Has the second phone checked iCloud since the edit? Did either phone encounter an error?

This plan gives Where two ways to investigate.

- In **Settings → iCloud Sync Status**, anyone can check whether Where is using iCloud and see the last download and upload this device observed. The new row sits immediately below **Privacy & Diagnostics**. [Settings plan](03-settings-sync-status.md) · [STU-362](https://linear.app/kve/issue/STU-362)
- In a Development build, **Developer → Logs → CloudKit Sync** will show individual attempts alongside a count of the records that changed locally. During the two-phone trial we can export the timeline from each phone and compare them. [Developer Logs outline](02-focus-and-export.md) · [STU-361](https://linear.app/kve/issue/STU-361)

Both views describe what happened on the device you’re holding. That distinction matters when you want to know whether a specific edit arrived.

## What a timeline can tell us

Suppose we edit Friday on phone A while phone B is open. Here’s an illustrative comparison of the two log files. Each phone records its own times in UTC.

| Time | Phone | Source | Observation |
| --- | --- | --- | --- |
| 18:40:01 | A | Local store history | Where updated one manual day. |
| 18:40:04 | A | CloudKit | An export succeeded after two seconds. |
| 18:40:10 | B | CloudKit | An import started. |
| 18:40:11 | B | Local store history | Another writer updated one manual day. |
| 18:40:12 | B | CloudKit | The import succeeded after two seconds. |

These events are consistent with the edit arriving. To verify it, open Friday on B and check that it says Ontario.

Why do we need that last step? CloudKit reports an import or export for a whole store. SwiftData records individual local changes, including writes by other processes on the same phone that share Where’s database. The two sources have no common identifier that ties a particular change to an import. Even a successful import can leave Friday untouched. [Apple mirroring events](https://developer.apple.com/documentation/coredata/nspersistentcloudkitcontainer/event) · [SwiftData transaction history](https://developer.apple.com/documentation/swiftdata/historytransaction) · [Apple sync diagnostics](https://developer.apple.com/documentation/technotes/tn3164-debugging-the-synchronization-of-nspersistentcloudkitcontainer)

## What we need to build

### Understand an attempt on one phone (US-01)

First we need to establish which CloudKit events belong to Where’s open database. We also need a count of local changes that we can display beside those events. [01 · Capture sync attempts and local changes](01-observe-sync-and-store-changes.md)

- **R-01.** Show the type of attempt, its original time and the outcome we observed. Distinguish a reported failure from an attempt whose ending we missed. If onboarding times out while waiting for an import, record the timeout separately.
- **R-02.** Count the inserts, updates and deletes we observed for each kind of record. Make gaps in observation visible. Reading the log must leave data, sync scheduling and onboarding decisions alone.

### Compare two phones after an edit (US-02)

Once we can see both sources in the ordinary log viewer, make it easy to find and share just the relevant events. [02 · Focus and export the timeline](02-focus-and-export.md)

- **R-03.** Give CloudKit Sync a named entry in the existing DEBUG Logs destination.
- **R-04.** Export every matching event, including earlier pages. Preserve original times and enough session and build information to interpret each file later.

### Check sync from regular Settings (US-03)

The Settings page can use the same CloudKit observations as Developer Logs. It needs only the latest attempt in each direction, so it can work when detailed logging and remote diagnostics are off. [03 · Show iCloud sync status](03-settings-sync-status.md)

- **R-05.** Make the new row searchable. Show both account availability and whether the open database uses iCloud. These can differ just after sign-in.
- **R-06.** Show each direction’s outcome and local time when known. Explain when Where stores data only on this device or lacks enough information to report activity.

## Design decisions

### What should we count? (Q-01, closed)

The owner wants the outcome of each sync attempt and the kinds and counts of records that changed locally. We count operations. If two transactions each update Friday, the log shows two manual-day updates. These entries omit record contents and before-and-after comparisons (X-01).

### Where should the comparison happen? (Q-02, closed)

The owner chose a view on each phone and a file from each that can be compared later. Periscope, the log viewer Where already uses, can filter by source, follow new entries, page through older ones and export every match. That covers the trial without building a second browser or syncing logs through iCloud (X-02). [PeriscopeTools](../../Shared/Periscope/PeriscopeTools/README.md)

### Could we miss the first import on a new phone? (Q-03, deferred)

Yes. An import can finish before Where starts saving logs to disk. Separately, when Where starts reading SwiftData history it takes the latest transaction as its starting point. A change before that point can be missing from the counts even when we have the CloudKit event.

For the first trial we’ll label those gaps. They don’t block collecting subsequent activity. If we need the missing interval to diagnose setup, use the store identity and relaunch results from phase 01 and onboarding phase 00 to investigate what earlier events we can reliably recover. The existing bootstrap logging issue tracks general improvements to early capture. [Capture plan](01-observe-sync-and-store-changes.md) · [Onboarding plan](https://github.com/kyleve/Stuff/pull/627) · [STU-37](https://linear.app/kve/issue/STU-37)

### What belongs in Settings? (Q-04, closed)

On December 2 the owner added the regular Settings page, specified its placement and supplied Ivory’s Sync Status screen as a visual reference. We’ll borrow its account section and separate rows for each direction. Where can report transfers for the store as a whole. Per-record times, confirmation that another phone received a change and a “Sync now” action are outside this read-only page (X-04). [Settings plan](03-settings-sync-status.md)

## How this fits with the other sync plans

For the [first rollout](https://github.com/kyleve/Stuff/pull/718), A restores a backup and uploads its history. B waits for an import into its own store, reads the saved choices and skips region setup when it finds them. Both plans can use the same test to identify the store. A log entry, or a gap in the log, must never decide whether setup can continue (X-03). [Onboarding and shared edits](https://github.com/kyleve/Stuff/pull/627)

The [two-store tests](https://github.com/kyleve/Stuff/pull/626) can replay a particular order of changes and check the saved values. The logs show what iOS reported on each phone. The December 12 rollout decision leaves both tools optional for the first transfer. Compare known days and saved regions on the phones to verify that the history arrived.

## Planning checkpoint

On December 2, 2026 we reviewed the developer and Settings paths against main at `f6c144165`, then revised the explanation after the owner found the first draft difficult to follow. The review covered Where’s history reader, Periscope’s filtering and export behavior, the Settings catalog, and how Where chooses a store after checking the iCloud account.

On December 9 we checked the plan again after bringing in main. Backup v12 preserves the same device IDs, so the distinction between the original editor and the local transaction writer still holds.

On December 12 the owner asked for [Settings](03-settings-sync-status.md) next. [PR #720](https://github.com/kyleve/Stuff/pull/720) now matches imports to an open SwiftData store for onboarding. Settings can use that work before [phase 01](01-observe-sync-and-store-changes.md) adds log entries and record counts. We have yet to compare a real event on a signed phone.

[PR #723](https://github.com/kyleve/Stuff/pull/723) implements phase 03 on `codex/where-icloud-sync-status` above #720. The lead integrated the observation and navigation work from the same checkout, verified the page and opened the draft. [The signed-phone check](03-settings-sync-status.md#resume-point) remains with the owner.

[Phase 01](01-observe-sync-and-store-changes.md) remains ready for separate work. [Phase 02](02-focus-and-export.md) stays an outline until both kinds of entries appear in Logs.

### Phase 03 review on December 12

The independent readability pass found that the dependency obscured the user experience and the relaunch wording suggested a saved history. The revised example leads with Friday and explains why activity can disappear. The independent technical pass against `041028a65` found that a single latest result could lose a successful onboarding import. The steps now keep readiness separate, cover the detail screen and Flyover, and leave account changes to the compatibility gate. The lead rechecked the route, startup and test boundaries against [STU-362](https://linear.app/kve/issue/STU-362). The page only reads observations. It changes no write or admission protocol. Both reviews cleared implementation. The December 13 check at 04:09 UTC found no conversation, review or inline comments on #637 at `31856bffd`.
