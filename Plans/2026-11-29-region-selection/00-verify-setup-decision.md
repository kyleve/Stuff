# 00. Wait for the Where import and read the saved picker choices

**Status** `ready` · **Dependencies** None · [Overview](README.md) · [STU-356](https://linear.app/kve/issue/STU-356) · [STU-183](https://linear.app/kve/issue/STU-183)

## Deliverable

When a fresh cloud-enabled phone opens Where, give the regular region picker the saved choices visible after a successful import into that phone’s Where store. Return the selections in their saved order with their existing appearances. A successful read can yield zero picks. Local-only operation reads its store immediately. A timeout, failed import or failed read gives onboarding a retryable result. This phase delivers the read side of US-01. [01](01-safe-onboarding.md) owns presentation and Save.

SwiftData uses Core Data’s automatic CloudKit mirroring. The system schedules an import for a fresh install and controls when it runs. Where can observe one completed import. Another phone may still have edits waiting to export, or more imports may follow. The picker therefore needs an editing baseline even after a successful wait. Reusing that baseline to identify explicit edits makes delayed changes safe. [SwiftData synchronization](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices) · [Apple TN3163](https://developer.apple.com/documentation/technotes/tn3163-understanding-the-synchronization-of-nspersistentcloudkitcontainer) · [Apple TN3164](https://developer.apple.com/documentation/technotes/tn3164-debugging-the-synchronization-of-nspersistentcloudkitcontainer) · [Apple DTS on the scope of import events](https://developer.apple.com/forums/thread/763876)

## Proposed flow

```mermaid
flowchart TD
    A["Admitted real store opening"] --> M{"Uses CloudKit?"}
    M -->|Yes| C["Observe before opening the store"]
    C --> I{"Matching import completed?"}
    I -->|Success| P["Read persisted picks in this store"]
    I -->|Failed or timed out| R["Wait and offer Retry"]
    R -->|Recheck this opening| I
    M -->|Local only| P
    P -->|Read failed| R2["Offer Retry and repeat the read"]
    R2 --> P
    P -->|Read succeeded, including zero picks| E["Give the regular picker its editing baseline"]
```

```swift
// Proposed bootstrap read. The store opening owns its observation and admission.
let opening = try await prepareAdmittedStore()
if opening.usesCloudKit {
    try await opening.waitForSuccessfulImport()
}
let baseline = try await opening.readPersistedRegionSelection()
return try opening.validateAdmissionAndReturn(baseline)
```

The existing bootstrap owns compatibility admission and the single prepared store. Attach observation before SwiftData constructs the mirrored container. Keep the result available to both recording-device discovery and the region reader, regardless of which reads first. Both fetch their own persisted records from that same store. Each phone confirms its own recording consent in the installation sidecar. When admission needs the local recorder’s confirmation, preserve that exception and recheck admission before exposing either store-backed read. Extend the documented pre-scope discovery allowance to these reads and retain the prepared store for scope creation. Services, GPS, intents and the durable log still wait for their existing launch steps. [Store preparation and recording discovery](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) · [Launch contracts](../../Where/WhereUI/Sources/Launch/AGENTS.md)

## Steps

1. **Prove the event can be attributed to this store.** Start with the current observer, which listens process-wide and accepts any successful import. In the first implementation slice, capture the opened SwiftData configuration’s actual URL and compare a real import’s public `Event.storeIdentifier` with the opened store’s identifier. One candidate is reading Core Data’s public store metadata at that URL and testing the UUID match. Exercise a second store and a reopened store under a new admission, including a late completion from the old opening. Record the verified mapping and lifetime on the supported OS before relying on it. If a public mapping cannot distinguish them, keep the cloud flow in its waiting state and revisit the observation approach before enabling it. [Current observer](../../Where/WhereCore/Sources/Persistence/CloudKitImportReadiness.swift) · [Event store identifier](https://developer.apple.com/documentation/coredata/nspersistentcloudkitcontainer/event/storeidentifier) · [Store UUID metadata](https://developer.apple.com/documentation/coredata/nsstoreuuidkey)
2. **Make the observation belong to the store opening.** Begin collecting candidate import events before starting the existing open task. Once the store identity is available, match the store and the current opening, including the event’s start time or observed start, so a retired opening’s delayed completion cannot release the next one. Keep a successful completion for callers that arrive after it, including recording-device discovery. Accept a finished successful import that changed zero rows. Ignore setup, export, foreign-store and in-progress notifications. Keep existing store-compatibility checks before opening and after suspension. Account transition or retirement cancels outstanding waiters and drops that opening’s evidence. Give repeated or overlapping waits independent cancellation and timeout handling.
3. **Make Retry useful.** Today a ten-second timeout permanently finishes the observer and discards later events. A bounded wait should release that caller to show Retry. Keep observing while the opening is live. If a matching import succeeds during the error screen, Retry can use that success immediately. Otherwise begin another bounded wait for a matching completion. Surface a matching import failure as retryable. If only the subsequent fetch failed, retry the read against the same valid opening. Reuse the prepared store throughout. A compatibility lockout keeps its existing recovery. Selecting a local-only store remains a compatibility decision independent of these timeouts.
4. **Read the picker baseline in one store snapshot.** Read the admitted data generation and the persisted primary-region records together through the store boundary. Reuse the persisted-only read introduced on the attribution stack where it preserves the needed fields. Carry saved membership, order, appearance (including an absent appearance), and author where available. Keep UI filtering and synthesized appearance separate from the stored baseline. Unavailable catalog choices remain untouched by the edit path in 01. On main the display read can synthesize California, New York and the EU when storage is empty. The picker should start with zero saved picks in that case. A successful read establishes only the picks visible now. This read requires no new CloudKit record, database version or backup conversion. [Store projections](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Persisted-only projection at the stack tip](https://github.com/kyleve/Stuff/blob/f10d81c09c280ce549e64278e2c5e5eabf81796e/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L2396-L2406) · [Generation and snapshot contract](../../Where/WhereCore/AGENTS.md)

## Acceptance and verification

| Scenario | Expected observation |
| --- | --- |
| A real import completes before store construction returns, or after the store opens but before the picker asks | In either order, both readers use that opening’s observed success without waiting for another import. Recording-device discovery and region setup share one prepared store. An unsolicited notification from a different opening, a foreign store, an export, or a stale admission cannot release a waiter. |
| B receives its first import, quits mid-setup, and relaunches while A makes no further writes | Exercise this on a signed device. Verify whether a fresh matching event arrives. If it does not, validate a public way to recover evidence of the earlier successful import for this same durable store, account and generation, then read the current snapshot. A foreign or superseded event cannot qualify. Keep timeout and Retry visible while evidence is unavailable. Resolve this case before rollout so a valid installation can finish without a new edit from A. |
| Import fails, the wait times out, a caller cancels, or import completes between timeout and Retry | No editable data or region writes on failure. Retry sees a later valid success. A canceled waiter leaves other waits usable. A retired opening cannot satisfy a retry in a new scope. |
| A saved New York and Ontario with custom order and appearance. Repeat with an unfamiliar ID, an absent appearance, actual selections equal to displayed defaults, and zero persisted choices | After a matching import, B receives the current snapshot. Presentation cannot turn an unseen row or a suggested default into an edit. A successful zero-row read is a valid empty baseline. A failed fetch stays a failure. |
| Local-only store, compatibility block, or account/generation change during a suspended read | Local-only opens and reads without an import wait. Blocked access stays blocked. Invalidate a stale baseline and obtain a fresh one in the admitted scope. |

Add deterministic event-order tests to a proposed `CloudKitImportReadinessTests` suite in WhereCoreTests. Extend [PrimaryRegionStoreTests](../../Where/WhereCore/Tests/PrimaryRegionStoreTests.swift) for persisted-empty versus display defaults and [WhereLaunchTests](../../Where/WhereUI/Tests/WhereLaunchTests.swift) for opening, reuse and retirement. Run `./test --only WhereCoreTests/CloudKitImportReadinessTests --only WhereCoreTests/PrimaryRegionStoreTests --only WhereUITests/WhereLaunchTests`, `./test --architecture-only` for the launch boundary and `./swiftformat --lint` after implementation. Test doubles control event order. On two signed Development builds using disposable data, establish A’s saved choices in iCloud, join with B, verify the store-identity match, and inspect the seeded picker. Repeat after a delayed import. Only the signed trial verifies actual Apple event delivery.

## Progress and recovery

- [ ] Verify store attribution on the target OS and record the evidence.
- [ ] Implement store-scoped waiting, Retry and the persisted baseline.
- [ ] Run the focused checks, review the branch, and record signed-device results before personal rollout.

November 29, 2026. The owner chose one seeded editor in fresh onboarding. That decision replaces the earlier plan to skip the picker using a synced decision bit. **Resume** with the store-identity proof and a regression for a foreign completion followed by a matching import. The implementation and signed-device checks await execution.
