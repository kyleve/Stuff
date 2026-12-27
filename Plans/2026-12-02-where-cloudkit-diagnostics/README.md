# Check iCloud sync in Settings and inspect activity in Developer Logs

Imagine correcting Friday’s entry from New York to Ontario on one phone. A few minutes later the other phone still shows New York. Did the first phone upload anything? Has the second phone checked iCloud since the edit? Did either phone encounter an error?

[PR #723](https://github.com/kyleve/Stuff/pull/723) added **Settings → iCloud Sync Status** below **Privacy & Diagnostics**. You can check whether this phone uses iCloud and see the latest upload and download it observed since opening the database. [Settings and device verification](03-settings-sync-status.md) · [STU-362](https://linear.app/kve/issue/STU-362)

If an upload failed and a retry succeeded, Settings shows the retry. The remaining work is to keep both attempts in **Developer → Logs**, alongside counts of local changes. A **CloudKit Sync** filter will let us export a timeline from each phone and compare them. [Developer Logs outline](02-focus-and-export.md) · [STU-361](https://linear.app/kve/issue/STU-361)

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

## What each phase delivers

### Understand an attempt on one phone (US-01)

Use the observer that already serves onboarding and Settings. Verify the store match on a signed phone, then record individual attempts and count changes in local history separately. [01 · Capture sync attempts and local changes](01-observe-sync-and-store-changes.md)

- **R-01.** Show the type of attempt, its original time and the outcome we observed. Distinguish a reported failure from an attempt whose ending we missed. If onboarding times out while waiting for an import, record the timeout separately.
- **R-02.** Count the inserts, updates and deletes we observed for each kind of record. Make gaps in observation visible. Reading the log must leave data, sync scheduling and onboarding decisions alone.

### Compare two phones after an edit (US-02)

Once we can see both sources in the ordinary log viewer, make it easy to find and share just the relevant events. [02 · Focus and export the timeline](02-focus-and-export.md)

- **R-03.** Give CloudKit Sync a named entry in the existing DEBUG Logs destination.
- **R-04.** Export every matching event, including earlier pages. Preserve original times and enough session and build information to interpret each file later.

### Check sync from regular Settings (US-03)

Settings reads the latest attempt in each direction directly from the observer. It works even when detailed logging and remote diagnostics are off. [03 · Show iCloud sync status](03-settings-sync-status.md)

- **R-05.** Make the new row searchable. Show both account availability and whether the open database uses iCloud. These can differ just after sign-in.
- **R-06.** Show each direction’s outcome and local time when known. Explain when Where stores data only on this device or lacks enough information to report activity.

## Design decisions

### What should we count? (Q-01, closed)

#### What should Where record for each CloudKit attempt and each kind of local data change?

The owner wants the outcome of each sync attempt and the kinds and counts of records that changed locally. We count operations. If two transactions each update Friday, the log shows two manual-day updates. These entries omit record contents and before-and-after comparisons (X-01).

### Where should the comparison happen? (Q-02, closed)

#### How should someone inspect and compare sync activity from two phones?

The owner chose a view on each phone and a file from each that can be compared later. Periscope, the log viewer Where already uses, can filter by source, follow new entries, page through older ones and export every match. That covers the trial without building a second browser or syncing logs through iCloud (X-02). [PeriscopeTools](../../Shared/Periscope/PeriscopeTools/README.md)

### Could we miss the first import on a new phone? (Q-03, deferred)

#### What sync events and local changes could Where miss if the first import finishes before diagnostics start?

Yes. An import can finish before Where starts saving logs to disk. Separately, when Where starts reading SwiftData history it takes the latest transaction as its starting point. A change before that point can be missing from the counts even when we have the CloudKit event.

For the first trial we’ll label those gaps. They don’t block collecting subsequent activity. If we need the missing interval to diagnose setup, use the store identity and relaunch results from phase 01 and onboarding phase 00 to investigate what earlier events we can reliably recover. The existing bootstrap logging issue tracks general improvements to early capture. [Capture plan](01-observe-sync-and-store-changes.md) · [Onboarding plan](https://github.com/kyleve/Stuff/pull/627) · [STU-37](https://linear.app/kve/issue/STU-37)

### What belongs in Settings? (Q-04, closed)

#### Which account and transfer details should the iCloud Sync Status page show?

On December 2 the owner added the regular Settings page, specified its placement and supplied Ivory’s Sync Status screen as a visual reference. Where follows that layout with an account section and a row for each transfer direction. Where can report transfers for the store as a whole. Per-record times, confirmation that another phone received a change and a “Sync now” action are outside this read-only page (X-04). [Settings plan](03-settings-sync-status.md)

## How this fits with the other sync plans

For the [first rollout](https://github.com/kyleve/Stuff/pull/718), A restores a backup and uploads its history. B waits for an import into its own store, reads the saved choices and skips region setup when it finds them. Onboarding and Settings now share the same store match. Onboarding remembers a successful import even if a later attempt fails. A log entry, or a gap in the log, must never decide whether setup can continue (X-03). [Onboarding and shared edits](https://github.com/kyleve/Stuff/pull/627)

The [two-store test plan](https://github.com/kyleve/Stuff/pull/626) covers replaying a particular order of changes and checking the saved values. The proposed logs will show what iOS reported on each phone. The December 12 rollout decision leaves both tools optional for the first transfer. Compare known days and saved regions on the phones to verify that the history arrived.

## Planning checkpoint

On December 2, 2026 we reviewed the developer and Settings paths against main at `f6c144165`, then revised the explanation after the owner found the first draft difficult to follow. The review covered Where’s history reader, Periscope’s filtering and export behavior, the Settings catalog, and how Where chooses a store after checking the iCloud account.

On December 9 we checked the plan again after bringing in main. Backup v12 preserves the same device IDs, so the distinction between the original editor and the local transaction writer still holds.

On December 12 the owner asked for [Settings](03-settings-sync-status.md) first. [#720](https://github.com/kyleve/Stuff/pull/720) introduced store matching for onboarding. [#723](https://github.com/kyleve/Stuff/pull/723) extended that observer and merged the Settings page into `main` on December 14. The owner’s [signed-phone and VoiceOver checks](03-settings-sync-status.md#resume-point) remain open.

On December 18 the owner asked to update and merge this plan. [Phase 01](01-observe-sync-and-store-changes.md#resume-point) is ready to implement when requested. [Phase 02](02-focus-and-export.md#when-to-refine-this-outline) remains an outline until both CloudKit events and local change summaries appear in the standard viewer. [Q-03](#could-we-miss-the-first-import-on-a-new-phone-q-03-deferred) stays deferred unless we need to recover events from before logging began.

### Phase 03 review on December 12

The independent readability pass found that the dependency obscured the user experience and the relaunch wording suggested a saved history. The revised example leads with Friday and explains why activity can disappear. The independent technical pass against `041028a65` found that a single latest result could lose a successful onboarding import. The steps now keep readiness separate, cover the detail screen and Flyover, and leave account changes to the compatibility gate. The lead rechecked the route, startup and test boundaries against [STU-362](https://linear.app/kve/issue/STU-362). The page only reads observations. It changes no write or admission protocol. Both reviews cleared implementation. The December 13 check at 04:09 UTC found no conversation, review or inline comments on #637 at `31856bffd`.

### Delivery review on December 18

The readability pass separated the page people can open today from the planned timeline. The source check against `main` at `7da7dcbc8` found that Settings keeps only the latest import and export and ignores setup events. Phase 01 now explains where to capture the missing transitions. The author checked the revised text against the implementation without a separate reviewer. The [device checks](03-settings-sync-status.md#resume-point) remain open.
