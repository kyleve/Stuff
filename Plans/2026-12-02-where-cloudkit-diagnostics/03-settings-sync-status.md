# 03. Show iCloud sync status in Settings

**Status** `executing`. [PR #723](https://github.com/kyleve/Stuff/pull/723) is in review. A signed phone still needs to confirm the event match.

After editing Friday on one phone, you might pick up the other and wonder when it last checked iCloud. You should be able to answer that from regular Settings even if you’ve never opened the developer tools or enabled diagnostic reporting.

Place **iCloud Sync Status** directly below **Privacy & Diagnostics**, before **Explore Features**. On iPhone, selecting it pushes a page. On iPad, it opens in the Settings detail column.

Following the owner’s Ivory example, use two native Form sections. The first explains whether Where can use iCloud. The second shows what this device last observed. For example, the second phone might show the following.

| Section | Row | Illustrative value |
| --- | --- | --- |
| iCloud Account | Account status | Available |
| | Where data | Uses iCloud |
| Sync Activity on This Device | Download from iCloud | Completed · Today at 4:23 PM |
| | Upload to iCloud | No activity observed |

This covers the Settings experience in US-03, requirements R-05 and R-06. It uses the check that identifies which database a sync event belongs to. This check comes from [onboarding in #720](https://github.com/kyleve/Stuff/pull/720) and also supports [phase 01](01-observe-sync-and-store-changes.md). It can proceed independently of the Developer Logs viewer. [Settings decision Q-04](README.md#design-decisions)

## Why show both the account and the store?

Imagine opening Where while signed out of iCloud. Where can open a database that stores changes only on this device. If you then sign in, the iCloud account may become available while Where is still using that local database. Showing only a green “Available” would make it easy to assume your next edit will upload.

The two rows can tell you exactly where things stand.

- **Account status** describes access to Where’s configured iCloud container. Allow for checking, available, signed out, restricted, temporarily unavailable and unable to check. Read the status when the page opens. While it’s visible, check again when the app returns to the foreground or the account changes. [Current account handling](../../Where/WhereCore/Sources/Compatibility/CloudKitDataCompatibilityTransport.swift) · [Apple’s account states](https://developer.apple.com/documentation/cloudkit/ckaccountstatus)
- **Where data** describes the database the app actually opened. It can keep saying “Stored on this device” after sign-in until Where opens a store that uses iCloud. For a build configured to store data only on the device, explain that directly and skip the account lookup. [How the build chooses storage](../../Where/Where/Sources/WhereBuildEnvironment.swift) · [How the account affects that choice](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift)

Keep the page read-only. Checking account access should never repeat the launch decision about whether the database is safe to open, write a compatibility version to iCloud or start a sync.

## What the activity rows mean

“Download from iCloud” describes the last import attempt Where observed on this device. “Upload to iCloud” does the same for exports. Each covers the whole store. For example, a completed download tells you when the operation finished. Open Friday to see whether that particular edit arrived.

Both rows use passive CloudKit observation. Only an import or export that we can match to the open store should update them. A local save, a setup event or a successful check of the compatibility record cannot tell us whether user data synced.

This small amount of information should be available in shipping and Development builds, including when logging is off. Reading Settings requires neither a Periscope log database nor the local change counts collected for Developer Logs.

### Describe what we know

| Observation | What the row should convey |
| --- | --- |
| Where uses a local-only store | Explain why sync activity is unavailable on this device. |
| We can’t identify the store for an event | Leave that event out. If matching is unsupported, explain that activity is unavailable. |
| We can identify events but have yet to see one in this direction | Say “No activity observed”. The phone could still have pending edits. |
| We saw an attempt start | Show its start time and last observed progress. If observation ended before completion, its outcome is unknown. |
| We saw it finish | Show success or failure and the finish time. Give a short explanation for a failure. |

Use the device’s locale and time zone for display. When you quit and reopen Where, “Completed at 4:23 PM” can become “No activity observed.” Explain that the page covers only this session. A previous result could belong to a different account, even if the database file has the same name.

### Keep older events from replacing a newer result

Suppose an upload fails and a retry succeeds. If the first failure reaches the page late, the successful retry should still be visible. Choose the latest attempt in each direction by its original start time and match updates by event ID. Once an attempt has finished, seeing its start again must preserve that outcome. [Apple event properties](https://developer.apple.com/documentation/coredata/nspersistentcloudkitcontainer/event)

When the account or open store changes, discard results from the previous one. This includes an account lookup that was still running when the switch happened.

## Implementation and verification

### Keep onboarding and Settings independent

Suppose a download succeeds while the database is opening and a second one fails a moment later. Onboarding can use the first success to read the saved regions. Settings should show the more recent failure. Check both results together so a change to one screen cannot silently change the other.

Start observing in `WhereBootstrap` before SwiftData opens. While waiting for the store identifier, keep the latest attempt per direction for each candidate store. Once the identifier is available, discard the other stores. Accept only events that began during this opening. If identification fails, discovery still needs proof of an import. An ordinary launch can continue with activity unavailable.

### Hand observation to the session

The bootstrap can go away once the session starts. Pass the observer to `WhereServices` so closing Settings leaves it running. Invalidate it when the services shut down. Let the existing compatibility gate retire the session on an account change. The replacement session checks the account when the page opens again.

Use the configured container for a read-only account check. Ignore cancelled and superseded answers. Use the shared Settings catalog and typed route for both layouts, and keep the quick summary in Data.

### Check the page and its boundaries

Use fixtures for account and transfer events. Run focused WhereCore and WhereUI suites with `./test --only`, including `WhereFlyoverCatalogTests` for screen registration. Run `./test --architecture-only` for the launch changes. Compare both `SettingsViewSnapshotTests` and `CloudSyncStatusViewSnapshotTests` with `./test --snapshots --only`.

- **Finding the page.** Verify the row order and search for “iCloud,” “download” and “upload.” Try both iPhone and iPad navigation. Follow the other storage rows by hiding the page and its search results in demo mode. [Settings catalog](../../Where/WhereUI/Sources/Settings/SettingsSearch.swift) · [Navigation](../../Where/WhereUI/Sources/Settings/SettingsDestinationView.swift) · [Catalog tests](../../Where/WhereUI/Tests/SettingsSearchTests.swift)
- **Reading the page.** Check that VoiceOver reads direction, outcome and time together. Try accessibility text sizes in light and dark appearance. Someone who cannot distinguish the status colors should still be able to read each result. [Settings snapshots](../../Where/WhereUI/SnapshotTests/SettingsViewSnapshotTests.swift) · [Settings documentation](../../Where/WhereUI/README.md)
- **Changing accounts.** Exercise each account state, including sign-in before a store that uses iCloud opens. Replace the account during a pending lookup, then deliver an event from the previous store. Neither late result should appear.
- **Following an attempt.** With diagnostics off, reproduce the example at the top of the page. Then deliver a failed upload, a successful retry, the older failure again and a duplicate start for the retry. The row should still show success. On a signed device, compare the direction and displayed time with a known CloudKit event for that store.

## What we verified on December 12

[Store observation](https://github.com/kyleve/Stuff/commit/05ba4faac481c1287d24385d2f5dfdf672ea556a) and [the Settings page](https://github.com/kyleve/Stuff/commit/d45a321b865f630f1d0f9abe1e1c2bbb283a1279) are in [PR #723](https://github.com/kyleve/Stuff/pull/723). On the iPhone 17 simulator with iOS 27.2, 188 tests passed across 12 selected suites. The [PR testing section](https://github.com/kyleve/Stuff/pull/723#testing) lists the commands. The tests supply CloudKit events and compare the SwiftData identifier with Core Data metadata from an isolated store.

A mounted test opened search results in compact and regular layouts. Another changed accounts during a suspended lookup and confirmed the old page disappeared. The accessibility hierarchy grouped each direction with its outcome and time. Spoken VoiceOver output remains unverified.

Large text initially split timestamps across lines. Moving the icons above the text gave the time the full row width. All 25 Settings images matched byte for byte on the final run with recording disabled. Architecture, formatting, catalog and symbol checks passed. Independent review caught a raw error description in a public log message. The message now uses fixed text. Only the restricted field receives the error.

## Resume point

The owner will handle the signed-phone trial. Compare the direction and local time shown on a signed build of #723 with a real CloudKit event for the open store. Record the build, OS, result and any gaps here. If the identifier does not match, keep activity unavailable and investigate before attributing a transfer to this store. Confirm the edit separately on the receiving phone.
