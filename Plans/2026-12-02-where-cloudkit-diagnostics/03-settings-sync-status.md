# 03. Show iCloud sync status in Settings

**Status** `blocked` on [device verification](#resume-point). The implementation merged in [#723](https://github.com/kyleve/Stuff/pull/723) on December 14, 2026.

## Summary

An available iCloud account can make a local-only database look as though it is syncing.

1. **Check account access and Where’s actual storage mode separately in Settings.**
2. **See the last upload and download observed on this device.** Neither confirms that a particular edit reached another phone.
3. **Verify the merged page on signed devices before closing this phase.**

## What the second phone can tell you

After editing Friday on one phone, you might pick up the other and wonder when it last checked iCloud. Open **Settings → iCloud Sync Status** to see what this phone observed, even if you’ve never opened the developer tools or enabled diagnostic reporting.

The searchable row sits directly below **Privacy & Diagnostics**, before **Explore Features**. Demo mode hides the row and its search results. On iPhone, selecting it pushes a page. On iPad, it opens in the Settings detail column.

The page follows the owner’s Ivory example with two native Form sections. The first explains whether Where can use iCloud. The second shows what this device last observed. For example, the second phone might show the following.

| Section | Row | Illustrative value |
| --- | --- | --- |
| iCloud Account | Account Status | Available |
| | Where Data | Uses iCloud |
| Sync Activity on This Device | Download from iCloud | Completed 12/14/2026, 4:23:00 PM |
| | Upload to iCloud | No activity observed |

Settings covers US-03, requirements R-05 and R-06. It uses the store check from [onboarding in #720](https://github.com/kyleve/Stuff/pull/720). [Phase 01](01-observe-sync-and-store-changes.md) can reuse that check for Developer Logs. [Settings decision Q-04](README.md#design-decisions)

## Why show both the account and the store?

Imagine opening Where while signed out of iCloud. Where can open a database that stores changes only on this device. If you then sign in, the iCloud account may become available while Where is still using that local database. Showing only a green “Available” would make it easy to assume your next edit will upload.

The two rows can tell you exactly where things stand.

- **Account Status** describes access to Where’s configured iCloud container. The page checks when it opens and when the app returns to the foreground. An account change retires the old session. The replacement session checks again when the page opens. [Current account handling](../../Where/WhereCore/Sources/Compatibility/CloudKitDataCompatibilityTransport.swift) · [Apple’s account states](https://developer.apple.com/documentation/cloudkit/ckaccountstatus)
- **Where Data** describes the database the app actually opened. It can keep saying “Stored on This Device” after sign-in until Where opens a store that uses iCloud. A local-only build explains that choice and skips the account lookup. [How the build chooses storage](../../Where/Where/Sources/WhereBuildEnvironment.swift) · [How the account affects that choice](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift)

The page is read-only. Checking account access leaves the launch decision in place. It neither writes a compatibility version to iCloud nor requests a sync.

## What the activity rows mean

“Download from iCloud” describes the last import attempt Where observed on this device. “Upload to iCloud” does the same for exports. Each covers the whole store. For example, a completed download tells you when the operation finished. Open Friday to see whether that particular edit arrived.

Both rows use passive CloudKit observation. Only an import or export that we can match to the open store should update them. A local save, a setup event or a successful check of the compatibility record cannot tell us whether user data synced.

The page works in shipping and Development builds with logging off. It reads the observer directly and needs no Periscope log database or local change counts.

### Describe what we know

| Observation | What the row should convey |
| --- | --- |
| Where uses a local-only store | Explain why sync activity is unavailable on this device. |
| We can’t identify the store for an event | Leave that event out. If matching is unsupported, explain that activity is unavailable. |
| We can identify events but have yet to see one in this direction | Say “No activity observed”. The phone could still have pending edits. |
| We saw an attempt start | Show “Started” and its start time. If observation ended before completion, its outcome is unknown. |
| We saw it finish | Show success or failure and the finish time. Give a short explanation for a failure. |

Where formats times in the device’s locale and time zone. After relaunch, a row that showed a completed transfer can say “No activity observed.” The page covers only this session because a previous result could belong to a different account, even if the database file has the same name.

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
- **Changing accounts.** Cover checking, available, signed out, restricted, temporarily unavailable and unable to check. Sign in while the open store still uses local storage. Replace the account during a pending lookup, then deliver an event from the previous store. Neither late result should appear.
- **Following an attempt.** With diagnostics off, reproduce the example at the top of the page. Then deliver a failed upload, a successful retry, the older failure again and a duplicate start for the retry. The row should still show success. On a signed device, compare the direction and displayed time with a known CloudKit event for that store.

## What we verified on December 12

[Store observation](https://github.com/kyleve/Stuff/commit/05ba4faac481c1287d24385d2f5dfdf672ea556a) and [the Settings page](https://github.com/kyleve/Stuff/commit/d45a321b865f630f1d0f9abe1e1c2bbb283a1279) were first reviewed in [PR #723](https://github.com/kyleve/Stuff/pull/723). On the iPhone 17 simulator with iOS 27.2, 188 tests passed across 12 selected suites. The [PR testing section](https://github.com/kyleve/Stuff/pull/723#testing) lists the commands. The tests supply CloudKit events and compare the SwiftData identifier with Core Data metadata from an isolated store.

A mounted test opened search results in compact and regular layouts. Another changed accounts during a suspended lookup and confirmed the old page disappeared. The accessibility hierarchy grouped each direction with its outcome and time. Spoken VoiceOver output remains unverified.

Large text initially split timestamps across lines. Moving the icons above the text gave the time the full row width. All 25 Settings images matched byte for byte on the final run with recording disabled. Architecture, formatting, catalog and symbol checks passed. Independent review caught a raw error description in a public log message. The message now uses fixed text. Only the restricted field receives the error.

## What landed on December 14

[#723](https://github.com/kyleve/Stuff/commit/add3d87476145008d3aec11fd218b8f53efb38f3) merged the observer and Settings page into `main`. The [final simulator run](https://github.com/kyleve/Stuff/pull/723#testing) at `14dbf1ce7` passed 336 tests across 22 suites, including onboarding, retries and Settings. The rebase preserved both patches. Those tests used controlled events, so the real transfer check remains open.

## Resume point

Use a signed build that includes #723. Record the build, OS and results here.

- Compare a real CloudKit event’s store identifier and start time with the open store and its opening time. Check the direction and displayed local time against the event. A finished attempt shows the end time. If the match fails, investigate before attributing the transfer to this store. Open the edited day on the receiving phone to confirm the value separately.
- With VoiceOver on, listen to both transfer rows. Confirm that each reads the direction, outcome and time together when a time is available.
