# 00. Wait for the Where import and read the saved picker choices

**Status** `ready` · **Dependencies** None · [Overview](README.md) · [STU-356](https://linear.app/kve/issue/STU-356) · [STU-183](https://linear.app/kve/issue/STU-183)

## When is it safe to show the picker?

Imagine setting up phone B while phone A already has New York and Ontario saved. A query on B can return an empty list in two quite different situations. The account might genuinely have no selections, or iCloud might still be copying them onto B. The query can succeed in both cases.

For a store that syncs with iCloud, wait until Apple reports a successful import into that store. Then read the saved choices. If the read succeeds, the picker can open even when the result is empty. If the import fails, the wait times out or the read fails, let the person Retry. A local-only store can read immediately.

Apple schedules imports. A successful import tells us that one batch finished. More changes can arrive while the picker is open, which is why the next phase also needs to protect those changes at Save. The picker and the recording recommendation can both read their own data after that first import. [Apple on local fetches and sync timing](https://developer.apple.com/documentation/technotes/tn3163-understanding-the-synchronization-of-nspersistentcloudkitcontainer) · [01 · Prefilled picker](01-safe-onboarding.md)

## 1. Find out which import belongs to Where

Today the observer hears import notifications from across the process. A success from some other database could let onboarding continue before Where has received any of its data. Apple includes a store identifier with every event. Our first task is to prove we can match that identifier to the database that Where opened on this phone.

Use a signed Development build and a disposable account. Capture an import and compare its identifier with the value available for the opened Where store. The public metadata at the configured store URL is one place to try. Record the OS, app revision and evidence for the match. Turn the example into a repeatable test that rejects an event for another store. [Current observer](../../Where/WhereCore/Sources/Persistence/CloudKitImportReadiness.swift) · [Event identifier for the store](https://developer.apple.com/documentation/coredata/nspersistentcloudkitcontainer/event/storeidentifier) · [Store metadata](https://developer.apple.com/documentation/coredata/nsstoreuuidkey)

### What if the person quits partway through setup?

Quit B after the first import and start it again while A makes no changes. Check whether iOS reports another matching success. If the original import was the only one, B could wait indefinitely for activity that already happened.

In that case, investigate whether SwiftData lets us recover the last successful event through a public API. Core Data offers an event request, but we need to demonstrate access from Where’s actual stack. Consider saving a local readiness result only if the trial shows a need. Any recovered success must belong to the same account, database and generation. A generation identifies the current history, which can change when someone replaces it from a backup. [Public event request](https://developer.apple.com/documentation/coredata/nspersistentcloudkitcontainereventrequest)

If either the identity check or the relaunch check fails, record what happened and keep setup waiting with Retry. Resolve the missing evidence before personal rollout. Remove temporary diagnostics once the results are recorded.

## 2. Let both setup screens use the same successful import

`WhereBootstrap.prepareStore()` already opens one container. Where checks compatibility before granting access to that store, then keeps it for device discovery and later service setup. This is the natural place to remember the import. The current discovery observer is too short-lived. Each call creates one, and its first success, cancellation or ten-second timeout ends observation permanently. [Bootstrap and admission](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) · [Launch contract](../../Where/WhereUI/Sources/Launch/AGENTS.md)

Start listening before the mirrored store opens so that an early completion is available when the first screen asks. Once the store is known, accept only a completed, successful import that matches it. Ignore exports and unfinished imports. Both readers can then proceed in their ordinary sequence without requiring a second event or overlapping waits.

If Where closes or replaces the store, invalidate pending reads and ignore late callbacks from that opening. Check that access is still valid on both sides of any asynchronous wait. For example, if someone switches iCloud accounts during setup, an import from the old account might finish after the new store opens. Only a matching import into the new store can release the wait.

## 3. Read the choices the person actually saved

The usual display path can suggest California and New York on an untouched store. Seeding an editor with those suggestions would make them look like choices the person already made. Use `SwiftDataStore.persistedPrimaryRegions()` instead. It already returns the selections Where can decode, in order, with their optional appearance and author. Main also tests its empty result. [Display defaults](../../Where/WhereCore/Sources/Persistence/WhereStore.swift) · [Persisted read](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Existing tests](../../Where/WhereCore/Tests/PrimaryRegionStoreTests.swift)

Read the current generation and choices together in one consistent snapshot. A failed fetch should leave Retry available. If the import already completed, retry the read. If an import finishes after a timeout while Retry is visible, that success can satisfy the next attempt on the same open store. Cancellation must also leave the next attempt usable.

Extend the set of reads allowed during launch so the picker can load saved choices before the app assembles its normal services. Keep the existing exception that lets the first recorder confirm a local choice before the compatibility check completes. Preserve launch order for service assembly, location recording and App Intents. Reading the picker requires no new synced record or backup format. [Snapshot contract](../../Where/WhereCore/AGENTS.md) · [Launch boundary](../../Where/Guidance/launch.md)

## Acceptance and verification

Use repeatable tests to control the order of events. The signed trial above establishes whether iOS actually supplies the evidence those tests simulate.

- **Early import.** Finish an import into another store first. Setup must keep waiting. Finish B’s import before store construction returns, then repeat with success just before the picker asks. Both readers should proceed after that one matching success.
- **Recovery.** Fail an import, time out and cancel a wait in separate runs. Keep account data read-only until Retry succeeds. Deliver a late success from the previous account and verify that it cannot release the new reader.
- **Saved choices.** Give A customized New York and Ontario. Verify the order, appearances and authors on B. Repeat with France to exercise a newly supported country. Separately try an unfamiliar ID, an absent appearance, choices identical to the display defaults and zero saved choices. An empty or wholly unrepresentable selection can display empty. Offer Retry if a saved row has corrupt authorship or the fetch throws. Inspect the raw rows to verify the read made no changes.
- **Relaunch.** Show on signed hardware that B can finish setup while A stays idle. Change the account, database or generation in turn and verify that stale evidence becomes unusable.
- **Local or blocked access.** Open a local-only store and read immediately. Trigger a compatibility lockout or retire the store during a read. In either failure case, withhold editable data.

Extend the existing WhereCore and WhereUI suites and add the focused readiness suite below. Run the architecture check because the picker moves a read earlier in launch. [Launch tests](../../Where/WhereUI/Tests/WhereLaunchTests.swift)

```sh
./test --only WhereCoreTests/CloudKitImportReadinessTests --only WhereCoreTests/PrimaryRegionStoreTests --only WhereUITests/WhereLaunchTests
./test --architecture-only
./swiftformat --lint
```

## Progress and recovery

- [ ] Record the store match and the result of reopening B while A stays idle.
- [ ] Share the verified observation and use the existing saved-region read during launch.
- [ ] Run the focused checks and record the signed results before personal rollout.

**Resume as of December 9, 2026.** Start with the signed trial in step 1 on matching builds that support account model v6. Implementation and device testing are pending.
