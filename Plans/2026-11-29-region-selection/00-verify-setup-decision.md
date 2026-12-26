# 00. Wait for the right import and check for saved regions

**Status** `blocked` on signed verification · **Dependencies** None · [Overview](README.md) · [STU-356](https://linear.app/kve/issue/STU-356) · [STU-183](https://linear.app/kve/issue/STU-183)

## Summary

An empty region list on a second phone can mean iCloud is still copying the first phone’s choices.

1. **Wait for a successful import into the right store before reading saved regions.** Local-only stores can read immediately.
2. **Offer Retry on failure or timeout.** Even a successful read describes only what has arrived so far.
3. **Verify the import signal on signed builds before using personal history.**

## Does this phone have saved regions yet?

Imagine setting up phone B while phone A already has New York and Ontario saved. A query on B can return an empty list in two quite different situations. The account might genuinely have no selections, or iCloud might still be copying them onto B. The query can succeed in both cases.

For a store that syncs with iCloud, wait for a successful import into that store. Then check for saved rows. If any exist, [phase 01](01-safe-onboarding.md) skips region setup. Only a successful read with no rows opens the regular empty picker. If the import fails, the wait times out or the read fails, offer Retry. A local-only store can read immediately. An explicit backup restore already bypasses region setup.

Apple schedules imports. One successful batch can contain New York while Ontario is still on the way. It can even contain no regions. An empty read describes this store at that moment. Phase 01 must protect later arrivals at Finish. [Apple on local fetches and sync timing](https://developer.apple.com/documentation/technotes/tn3163-understanding-the-synchronization-of-nspersistentcloudkitcontainer) · [01 · Join without replacing regions](01-safe-onboarding.md)

## 1. Find out which import belongs to Where

The observer hears import notifications from across the process. A success from some other database could let onboarding continue before Where has received any of its data. Apple includes a store identifier with every event. Compare it with the identifier that SwiftData exposes for the single configuration on the opened container.

Use a signed Development build with [CloudKit enabled](../../Where/Where/README.md#cloudkit-rollout-and-device-validation) and a disposable account. A [Where Dev download](../../Where/DISTRIBUTION.md) from this revision uses Development iCloud. A regular Xcode install stays local. Capture an import and compare its identifier with the value available for the opened Where store. The simulator check compares SwiftData’s identifier with the public metadata at the configured store URL. The signed check must also compare the real notification. Record the OS, app revision and evidence for the match. Turn the example into a repeatable test that rejects an event for another store. [Current observer](../../Where/WhereCore/Sources/Persistence/CloudKitImportReadiness.swift) · [Event identifier for the store](https://developer.apple.com/documentation/coredata/nspersistentcloudkitcontainer/event/storeidentifier) · [Store metadata](https://developer.apple.com/documentation/coredata/nsstoreuuidkey)

### What if the person quits partway through setup?

Quit B after the first import and start it again while A makes no changes. Check whether iOS reports another matching success. If the original import was the only one, B could wait indefinitely for activity that already happened.

In that case, investigate whether SwiftData lets us recover the last successful event through a public API. Core Data offers an event request, but we need to demonstrate access from Where’s actual stack. Consider saving a local readiness result only if the trial shows a need. Any recovered success must belong to the same account, database and generation. A generation identifies the current history, which can change when someone replaces it from a backup. [Public event request](https://developer.apple.com/documentation/coredata/nspersistentcloudkitcontainereventrequest)

If either the identity check or the relaunch check fails, record what happened and keep setup waiting with Retry. Resolve the missing evidence before personal rollout. Remove temporary diagnostics once the results are recorded.

## 2. Use the same import for region setup and device discovery

`WhereBootstrap.prepareStore()` already opens one container. Where checks compatibility before granting access to that store, then keeps it for device discovery and later service setup. This is the natural place to remember the import. The old discovery observer lasted for one call. A timeout stopped observation, so Retry could miss the import that had just finished. [Bootstrap and admission](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) · [Launch contract](../../Where/WhereUI/Sources/Launch/AGENTS.md)

Start listening before the mirrored store opens so that an early completion is available when the first screen asks. Once the store is known, accept only a completed, successful import that matches it. Ignore exports and unfinished imports. Both readers can then proceed in their ordinary sequence without requiring a second event or overlapping waits.

If Where closes or replaces the store, invalidate pending reads and ignore late callbacks from that opening. Check that access is still valid on both sides of any asynchronous wait. For example, if someone switches iCloud accounts during setup, an import from the old account might finish after Where reopens the same App Group file. Test that case even if the file identifier stays the same. Only a matching import into the new store can release the wait.

## 3. Read the choices the person actually saved

Where can suggest California and New York on an untouched store. The existing `SwiftDataStore.persistedPrimaryRegions()` correctly omits those display defaults, but it also filters out unfamiliar region IDs. If every saved ID is unfamiliar, the returned list looks empty.

Use the existing store fetch to tell onboarding whether the current history has any saved rows **before** filtering them for display. One row is enough to skip the picker. Keep the existing checks for corrupt data. The reader needs no new synced flag, list of display values or count of the records still in transit. [Display defaults](../../Where/WhereCore/Sources/Persistence/WhereStore.swift) · [Persisted read](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Existing tests](../../Where/WhereCore/Tests/PrimaryRegionStoreTests.swift)

Read the current generation and presence of saved rows together in one consistent snapshot. A failed fetch should leave Retry available. If the import already completed, retry the read. If an import finishes after a timeout while Retry is visible, that success can satisfy the next attempt on the same open store. Cancellation must also leave the next attempt usable.

Extend the set of reads allowed during launch so setup can check for saved choices before the app assembles its normal services. Keep the existing exception that lets the first recorder confirm a local choice before the compatibility check completes. Preserve launch order for service assembly, location recording and App Intents. This check requires no new synced record or backup format. [Snapshot contract](../../Where/WhereCore/AGENTS.md) · [Launch boundary](../../Where/Guidance/launch.md)

## Acceptance and verification

Use repeatable tests to control the order of events. The signed trial above establishes whether iOS actually supplies the evidence those tests simulate. These checks cover [US-01 and US-03, especially R-01 and R-07](README.md#stories-and-requirements).

- **Early import.** Finish an import into another store first. Setup must keep waiting. Finish B’s import before store construction returns, then repeat with success just before setup checks the regions. Both readers should proceed after that one matching success.
- **Recovery.** Fail an import, time out and cancel a wait in separate runs. Keep account data read-only until Retry succeeds. Deliver a late success from the previous account and verify that it cannot release the new reader.
- **Saved choices.** Give A customized New York and Ontario. Confirm B reports saved rows. Repeat with France, an unfamiliar ID alone, an absent appearance, choices identical to the display defaults and more choices than the picker displays. Only the case with no stored rows should report an empty result. Offer Retry if a saved row has corrupt authorship or the fetch throws. Inspect the raw rows to verify the read made no changes.
- **Relaunch.** Show on signed hardware that B can finish setup while A stays idle. Change the account, database or generation in turn and verify that stale evidence becomes unusable.
- **Local or blocked access.** Open a local-only store and read immediately. Trigger a compatibility lockout or retire the store during a read. In either failure case, withhold editable data.

Extend the existing WhereCore and WhereUI suites and add the focused readiness suite below. Run the architecture check because onboarding moves a read earlier in launch. [Launch tests](../../Where/WhereUI/Tests/WhereLaunchTests.swift)

```sh
./test --only WhereCoreTests/CloudKitImportReadinessTests --only WhereCoreTests/PrimaryRegionStoreTests --only WhereUITests/WhereLaunchTests
./test --architecture-only
./swiftformat --lint
```

## Progress and recovery

On December 12 the owner deferred the signed rehearsal and requested both implementation phases. The app now observes imports before opening the mirrored store. It uses [SwiftData’s store identifier](https://developer.apple.com/documentation/swiftdata/modelcontainer/storeidentifier%28forconfigurationnamed%3A%29) for that configuration. It rejects older imports that began before this opening. A separate per-opening ID and the compatibility grant keep a stale decision from following the same file into a new session.

- [x] Match imports, share the first success across setup reads and support Retry. The [observer tests](../../Where/WhereCore/Tests/CloudKitImportReadinessTests.swift) compare a temporary SQLite store’s identifier with Core Data metadata. They inject the event fields, including a foreign success, a late failure and an old account’s import.
- [x] Read presence and generation in a single snapshot. Check unknown and corrupt rows, admission changes and a local store shared by both readers.
- [ ] **Signed check.** Use disposable data to compare a real import with the expected identifier, then quit and reopen B while A stays idle. No success carries across launches. If iOS supplies no new event, setup will wait and offer Retry. Resolve that case before using personal data.

Review caught a stale store held by the compatibility test fixture. It now hands off only a store prepared for discovery. A failed opening releases its store so the next request can start fresh. The [lockout model](../../Where/Specifications/CompatibilityLockout/README.md) still covers opening identity, admission and retirement. All 22 cases of `./tla-check CompatibilityLockout` produced their expected outcomes. The model does not simulate CloudKit delivery or transaction commits.

On iPhone 17 with iOS 27.2, all 162 tests passed. The run included the architecture and host checks. SwiftFormat, the Core catalog and agent guidance checks passed.

```sh
./test --only WhereCoreTests/CloudKitImportReadinessTests --only WhereCoreTests/PrimaryRegionStoreTests --only WhereUITests/WhereLaunchTests --only WhereUITests/WhereCompatibilityModelTests --only WhereCoreTests/WhereServicesTests --only WhereCoreTests/LocationIngestorTests --only WhereUITests/DeveloperOnboardingModelTests
```

[Phase 01](01-safe-onboarding.md#implementation-and-verification) now uses this result. Resume with the signed check above before trying the flow with personal history.
