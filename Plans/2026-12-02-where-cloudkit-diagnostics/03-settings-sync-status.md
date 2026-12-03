# 03. Show iCloud sync status in Settings

**Status** `outline` · **Depends on** the signed store-identity result in [01](01-observe-sync-and-store-changes.md) · **Story** US-03 · **Requirements** R-05, R-06 · [Decision Q-04 and exclusions](README.md#design-decisions)

Place **iCloud Sync Status** immediately below **Privacy & Diagnostics** in the Settings list, before **Explore Features**. Open it as a normal pushed Settings page on iPhone and in the Settings detail column on iPad. Follow Ivory’s example with two native Form sections. The first answers “Can Where use iCloud?” The second answers “What did this phone last see?” For example, someone checking a second phone after editing a day on the first might see:

| Section | Row | Illustrative detail |
| --- | --- | --- |
| iCloud Account | Account status | Available |
| | Where data | Uses iCloud |
| Sync Activity on This Device | Download from iCloud | Completed · Today at 4:23 PM |
| | Upload to iCloud | No activity observed |

## Account and storage

Use the account status for Where’s configured CloudKit container. Show checking, available, signed out, restricted, temporarily unavailable or unable to check. “Where data” describes the opened store. For a build configured for local storage, show “Stored on this device” and skip the account probe. A cloud-configured build can also open a local-only store when signed out. After sign-in, the account may show “Available” while Where data still says “Stored on this device” until a mirrored store opens. Refresh the read-only account status on entry, foreground and account changes while visible. Reading this page must never run compatibility admission, write a version record or start sync. [Build storage selection](../../Where/Where/Sources/WhereBuildEnvironment.swift) · [Admitted storage](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Existing account transport](../../Where/WhereCore/Sources/Compatibility/CloudKitDataCompatibilityTransport.swift) · [Apple account states](https://developer.apple.com/documentation/cloudkit/ckaccountstatus)

## Activity

Use the attributed import and export events for the current Where store. Share the passive observation from 01 across its consumers. The Settings page needs only the most recent attempt in each direction. It works across shipping and Development builds without a Periscope store, local history counts or permission to forward diagnostics. Only a verified store event can update a row. Setup, compatibility traffic and local database saves have different meanings. In a local-only store explain why activity is unavailable.

Show an observed start, a completed attempt with its finish time, or a failure with its time and a short explanation. Choose the latest attempt by its original start time. Match updates by event ID and preserve a terminal outcome on replay. Format dates in the device’s locale and time zone. Use “No activity observed” when Where has yet to see an attempt. Pending edits cannot be inferred from that state. After a relaunch, use previous activity only if its account and store can still be verified. An unfinished event from a previous session has an unknown outcome. Discard stale account lookups and events on account or store replacement. A successful upload describes an operation on this device. Receipt of an individual edit requires checking the receiving device. [Apple mirror event](https://developer.apple.com/documentation/coredata/nspersistentcloudkitcontainer/event)

## Refinement and evidence

Use 01’s signed result to refine the two status rows. If the mapping is verified, exercise its import, export and store-swap fixtures and check what remains observable on relaunch before choosing how to retain a last-known result. If attribution is unavailable, show account and storage status with activity explicitly unavailable. Refinement can proceed independently of the focused viewer in 02.

- Verify ordering and Settings search for “iCloud,” “download” and “upload.” Route to the destination through the shared compact and column navigation. Follow the storage section’s demo visibility in both the list and search. [Settings catalog](../../Where/WhereUI/Sources/Settings/SettingsSearch.swift) · [Navigation](../../Where/WhereUI/Sources/Settings/SettingsDestinationView.swift) · [Catalog tests](../../Where/WhereUI/Tests/SettingsSearchTests.swift)
- Exercise signed-out, restricted, unknown, local-only and available states, including sign-in before a mirrored store opens. Show a completed download beside an unseen upload, then an upload failure followed by success. Deliver the older failure late and replay the start of the successful attempt. The successful upload should remain visible. Replace the account during a pending lookup and deliver an event from the retired store. Check both activity rows with diagnostic capture off.
- Check VoiceOver reads direction, result and time together, and that a status remains legible without color at accessibility text sizes in light and dark appearance. Verify placement and navigation in Where, then compare a signed phone’s displayed time and direction with a known observed event. [Settings snapshots](../../Where/WhereUI/SnapshotTests/SettingsViewSnapshotTests.swift) · [Settings documentation](../../Where/WhereUI/README.md)
