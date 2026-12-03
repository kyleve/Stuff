# Check iCloud sync in Settings and inspect activity in Developer Logs

Open **Settings → iCloud Sync Status**, directly below **Privacy & Diagnostics**, to see whether Where can use iCloud and when this phone last observed a download or upload. The page uses Ivory’s grouped account and activity rows as its visual reference. [STU-362](https://linear.app/kve/issue/STU-362)

On either Development phone, open **Developer → Logs → CloudKit Sync**. See when Where’s store imported or exported, how the attempt ended, and which kinds of rows changed in the local store. Export the focused timeline from each phone to compare the two runs. [STU-361](https://linear.app/kve/issue/STU-361)

## What a timeline can tell us

These are illustrative entries from two local files for a disposable trial. A tester edits a manual day on A and later verifies the saved value in Where on B.

| Time (UTC) | Phone | Source | Observation |
| --- | --- | --- | --- |
| 18:40:01 | A | Local store history | Manual day · 1 update by this store instance |
| 18:40:04 | A | CloudKit mirroring | Export succeeded · 2 seconds |
| 18:40:10 | B | CloudKit mirroring | Import started |
| 18:40:11 | B | Local store history | Manual day · 1 update by another writer |
| 18:40:12 | B | CloudKit mirroring | Import succeeded · 2 seconds |

Apple reports setup, import and export events with a store identifier, event ID, timing, success and optional error. SwiftData separately reports transactions with a timestamp, author and inserted, updated or deleted persistent identifiers. The public APIs expose no common operation ID for joining the two streams. A sibling app process can also write the local store. Keep each source visible. A successful export on A establishes its local export outcome. Verifying delivery of a particular edit still requires observing the value on B. [Apple mirroring events](https://developer.apple.com/documentation/coredata/nspersistentcloudkitcontainer/event) · [SwiftData transaction history](https://developer.apple.com/documentation/swiftdata/historytransaction) · [Apple sync diagnostics](https://developer.apple.com/documentation/technotes/tn3164-debugging-the-synchronization-of-nspersistentcloudkitcontainer)

## Planning checkpoint

December 2, 2026. The owner requested per-phone developer diagnostics, then expanded this plan to include a read-only page in regular Settings. Source review used main at `f6c144165`. [01 · Capture the observations](01-observe-sync-and-store-changes.md) is ready to begin with a signed example. Two outlines follow. [02 · Focus and export](02-focus-and-export.md) uses the captured developer events. [03 · Show sync status in Settings](03-settings-sync-status.md) uses the verified store event source and can proceed independently of the log viewer. Implementation awaits a separate request.

| Story | Requirement and acceptance | Owner |
| --- | --- | --- |
| US-01 · I want to understand an attempt on this phone | R-01 show the direction, original time and known outcome for the admitted Where store. A failed attempt, an unfinished observation and an onboarding wait that timed out have distinct meanings. | [01](01-observe-sync-and-store-changes.md) |
| US-01 | R-02 show the observed insert, update and delete counts by record kind. Preserve missing or partial coverage. Looking at logs must never request an import, write Where data or alter readiness. | [01](01-observe-sync-and-store-changes.md) |
| US-02 · I want to compare A and B after an edit | R-03 provide a named view in the existing DEBUG Logs destination. R-04 export each phone’s matching history, including source times and session/build context, across pagination. | [02](02-focus-and-export.md) |
| US-03 · I want to check sync on this phone from Settings | R-05 place a searchable **iCloud Sync Status** row immediately below **Privacy & Diagnostics**. Show the account’s availability and whether the current Where store uses iCloud. | [03](03-settings-sync-status.md) |
| US-03 | R-06 show the latest observed download and upload separately, with their outcomes and local times when known. Unknown activity and local-only storage have explicit states. The page works with Developer Logs and remote diagnostics turned off. | [03](03-settings-sync-status.md) |

## Design decisions

| ID | Status | Decision and evidence |
| --- | --- | --- |
| Q-01 | closed | The owner chose outcomes and local counts. Count each history change under its recorded operation and model kind. Two updates to one row in separate transactions count as two updates. Describe these as observed changes. Individual record contents and before/after diffs are outside scope (X-01). |
| Q-02 | closed | The owner chose one view on each phone and comparable files. Use Periscope’s existing store, scope queries, event details and NDJSON export. A combined in-app viewer and syncing logs through iCloud are outside scope (X-02). [PeriscopeTools](../../Shared/Periscope/PeriscopeTools/README.md) |
| Q-03 | deferred | Can the fresh-install import be recovered if it finished before durable logging attached? Each source has its own coverage interval. Report activity once that source is observing and the log can retain it. History before the classifier’s initial cursor and events lost before sink attachment are unknown. Share the signed store-identity and relaunch proof with onboarding phase 00. Revisit historical recovery only if the trial needs the missing interval. [Onboarding plan](https://github.com/kyleve/Stuff/pull/627) · [Bootstrap logging issue](https://linear.app/kve/issue/STU-37) |
| Q-04 | closed | The owner supplied Ivory’s Sync Status screen, specified the row placement and chose to add it to this plan on December 2. Adopt its account and directional activity layout for Where’s mirrored store as a whole. Per-record transfer times, a “Sync now” action and cross-device delivery claims are outside this status page (X-04). [Settings outline](03-settings-sync-status.md) |

The [two-store fuzzer](https://github.com/kyleve/Stuff/pull/626) can reproduce delivery orders and check saved values. This viewer provides evidence during the signed-device trial. The [onboarding fix](https://github.com/kyleve/Stuff/pull/627) still owns its import wait and edit-only Save. A log entry or an empty log never grants permission to continue setup (X-03). This tool can land independently of those fixes. First-import labeling depends on proving that the event belongs to the opened store.

Review compared a separate browser with a focused Periscope query. The existing viewer already pages, follows new events and exports every matching event. The Settings revision was checked against the Settings catalog, account transport, storage admission and the Development capture boundary on December 2. Settings can consume the same attributed activity without enabling detailed logs or history counts. The signed trial, event-to-store mapping on the supported OS and runtime cost of summarizing history remain unverified.
