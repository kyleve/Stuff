# 00. Wait for the Where import and read the saved picker choices

**Status** `ready` · **Dependencies** None · [Overview](README.md) · [STU-356](https://linear.app/kve/issue/STU-356) · [STU-183](https://linear.app/kve/issue/STU-183)

## Deliverable

When B joins A’s account, the existing bootstrap waits for evidence of a successful import into B’s admitted Where store, then reads the saved choices. Return the choices in saved order with their stored appearances. A successful empty read is valid. A cloud failure, timeout or read failure offers Retry. Local-only operation reads immediately. [01 · Prefilled picker](01-safe-onboarding.md) consumes this result for presentation and Save.

Main already has the two owners this needs. `WhereBootstrap.prepareStore()` opens one container and retains it for discovery and scope creation. `SwiftDataStore.persistedPrimaryRegions()` returns the stored choices it can decode, including order, optional appearance and author. Its empty-store behavior already has a unit test. The ordinary display read can synthesize California, New York and the EU. Keep those suggestions out of the editing baseline. [Bootstrap](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) · [Persisted read](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Existing tests](../../Where/WhereCore/Tests/PrimaryRegionStoreTests.swift)

A local fetch alone cannot tell a valid empty account from an import that is still pending. Apple schedules mirroring. A completed import is evidence for that batch, and later batches may still arrive. [Apple on local fetches and sync timing](https://developer.apple.com/documentation/technotes/tn3163-understanding-the-synchronization-of-nspersistentcloudkitcontainer)

## Steps

1. **Prove the signal on a signed Development build.** The existing observer listens process-wide. Capture an import’s public store identifier and compare it with the identifier available for the opened Where store. Store metadata at the configuration URL is one candidate. Use a disposable account and record the OS, app revision and successful match. Reuse that identifier in a deterministic test that rejects a different store’s event. Quit mid-onboarding and relaunch while A stays idle. Record whether another matching success arrives. If it does not, evaluate a public way to recover the earlier success for this same account, durable store and generation. Apple exposes a Core Data event request. Verify access from this SwiftData stack before designing around it. If either proof fails, record the observation, retain the waiting/Retry behavior and revisit the signal before rollout. Remove any temporary diagnostics after recording the result. [Existing observer](../../Where/WhereCore/Sources/Persistence/CloudKitImportReadiness.swift) · [Store identifier](https://developer.apple.com/documentation/coredata/nspersistentcloudkitcontainer/event/storeidentifier) · [Store metadata](https://developer.apple.com/documentation/coredata/nsstoreuuidkey) · [Public event request](https://developer.apple.com/documentation/coredata/nspersistentcloudkitcontainereventrequest)
2. **Use the existing opening and observer.** Discovery currently creates a new observer per call. Its first successful import, cancellation or ten-second timeout finishes it permanently. Observe before opening the mirrored store, match the evidence proved in step 1, and retain that result with the prepared opening for both onboarding readers. An event from a retired opening or a foreign store, an export and an in-progress import cannot release either reader. Retirement invalidates the opening and its pending reads. Reuse the existing admission checks before and after suspension. Keep the ordinary readers sequential unless an actual caller requires overlapping waits. [Bootstrap and admission](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) · [Launch contract](../../Where/WhereUI/Sources/Launch/AGENTS.md)
3. **Read after success, retry the operation that failed.** Read generation and persisted choices together through the current store snapshot. A failed fetch leaves the user on Retry. A matching import arriving after timeout can satisfy Retry in the same opening. A failure or cancellation must leave a later caller able to read. The existing first-recorder compatibility exception permits local confirmation before opening. Keep that route and extend the permitted pre-scope reads to the picker. Service assembly, location recording and App Intents keep their existing launch order. [Snapshot contract](../../Where/WhereCore/AGENTS.md) · [Launch boundary](../../Where/Guidance/launch.md)

Start with one successful observation in the existing opening. Introduce a durable readiness record only if the idle-A relaunch proves it necessary and its account and generation can be validated. The read itself needs no new synced record or archive version.

## Acceptance and verification

| Scenario | Expected result |
| --- | --- |
| A foreign store finishes importing, then B’s store finishes. B’s own success arrives before construction returns or before the picker asks. | The foreign success does not open setup. The matching success releases it. Both region and recording-device reads use the admitted store with no second import required. |
| Import fails, times out or the waiting task is cancelled. A matching import then completes while the Retry screen is visible. | Editable account data is unavailable on failure. Retry obtains the saved data. A late completion from a retired account or opening cannot authorize the new one. |
| A saved customized New York and Ontario. Repeat with an unfamiliar ID, absent appearance, explicit choices equal to the display defaults and zero saved choices. | B reads the representable selections in saved order, with real authors. Only the genuinely empty or unrepresentable selection displays empty. Reading causes no mutation. A corrupt authored row or failed fetch stays retryable. |
| B relaunches mid-setup and A makes no new writes. | A signed trial demonstrates B can finish using valid evidence from its own store. Account change, a different store or a superseded generation invalidates stale evidence. |
| Local-only opening, compatibility lockout or retirement during the read. | Local-only returns immediately. Blocked or retired access returns no editable account data. |

Extend the existing WhereCore and WhereUI tests at the observation and launch boundaries. Cover a foreign completion, a missed early success, Retry after timeout, retirement, and an error from the persisted read. For the proposed new readiness suite run `./test --only WhereCoreTests/CloudKitImportReadinessTests --only WhereCoreTests/PrimaryRegionStoreTests --only WhereUITests/WhereLaunchTests`. Run `./test --architecture-only` for the launch-boundary change and `./swiftformat --lint` after implementation. Test doubles establish ordering. Signed hardware establishes actual Apple event delivery. [Launch tests](../../Where/WhereUI/Tests/WhereLaunchTests.swift)

## Progress and recovery

- [ ] Record the store-identity and idle-relaunch results on the supported OS.
- [ ] Integrate the verified observation and existing persisted read at the bootstrap.
- [ ] Run the focused checks and record the signed results before personal rollout.

**Resume as of December 2, 2026.** Begin with the signed store-identity proof. Account model v5 and the persisted-region projection are already on main. No implementation or signed trial has run as part of this plan.
