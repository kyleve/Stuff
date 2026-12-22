# Can a local scan miss an import or wait forever for identity?

**Falsified** for advancing the checkpoint to the end of an in-flight scan, trusting an earlier read check, saving after an adjacent check, or requiring identity to finish before local work.

**Verified for these model bounds and assumptions** for an inspected prefix plus a conditional read and save. **Falsified for the adjacent SwiftData check.** TLC assumes the final comparison and each effect can be atomic relative to every writer. The app's actor alone cannot supply that guarantee.

On December 18 the [revised store](https://github.com/kyleve/Stuff/blob/d85cb1241805e7e2dfcadcf45f545f94d472c21a/Where/WhereCore/Sources/Persistence/CheckedRecordContext.swift) still compared the history head before calling `save`. [The on-disk test](../../WhereCore/Tests/StoreRemoteChangeSourceTests.swift) `commitAfterHistoryCheck` used `willSave` to commit a v7 edit through another container after this comparison. The pending deletion erased the edit. This is the save interval modeled by `Adjacent.cfg`. Other conflict mechanisms remain unverified.

This extends [CompatibilityRefresh](../CompatibilityRefresh/README.md) for [experiment A](../../../Plans/2026-12-18-where-offline-compatibility/02-protocol-evidence.md#experiment-a--local-access-and-handoff). The separate algorithm keeps the original timer checks intact and removes their assumption that verification returns.

## Boundary

The [baseline](https://github.com/kyleve/Stuff/tree/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where) is `aff98d4b1fe823ac375ac4be0dd84813a98813bb`. An established A installation has verified v6 history. A scheduled request reads and edits one day, then records one authorized sample. Identity can stay pending forever. The durable compatibility checkpoint remains an [option in 03a](../../../Plans/2026-12-18-where-offline-compatibility/03a-production-handoff.md#known-design-and-assumptions). [CompatibilityLocalInspection](../CompatibilityLocalInspection/README.md) checks 03's full local scans with no persisted cursor, including results that arrive after the inspection is superseded.

| Model facts and labels | Source or proposed boundary |
| --- | --- |
| `remote`, `history`, `notified` · `RaiseMinimum`, `PhysicalCommit`, `Notify` | A remote change to 7 may precede a local import. The first physical commit carries the then-current 6 or 7. An optional second sibling commit carries 6. The [observer](../../WhereCore/Sources/Persistence/StoreRemoteChangeSource.swift#L93-L116) can coalesce, lag or miss the wake. A commit becomes visible with its history row. |
| `identity`, `always` · `IdentityResult`, `LosePermission` | Foreground and headless launches both reach the [compatibility gate](../../WhereUI/Sources/Launch/WhereLaunchSteps.swift#L312-L318). Today's [coordinator](../../WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L227-L244) awaits identity before version. Here a matched A, an unavailable ID and a held request all permit isolated work. B blocks it. Losing Always permission prevents a new recording. |
| `phase`, `captured`, `inspected` · `CaptureHead`, `InspectPrefix` | Proposed serialized local scan. Capture the upper transaction ID and inspect records through it. [Today's classifier](../../WhereCore/Sources/Persistence/StoreRemoteChangeSource.swift#L133-L158) advances through fetched IDs in memory and filters authors. It starts at the latest ID, so it cannot prove prior rows compatible on restart. |
| `cursor`, `floor`, `reviewed`, `expiry`, `failed` · `PersistCheckpoint`, `ExpireToken` | Proposed atomic evidence record for one store, account and format. Save only through the captured prefix. One save may fail and retry. Expiry invalidates the cursor, forcing another full inspection while preserving the floor. `reviewed` tracks covered transaction IDs for TLC. |
| `life` · `Terminate`, `Relaunch` | Death drops partial inspection and local operations. Restart schedules a local check from durable evidence, even without a wake. An observed B stays blocked across restart. [CompatibilityHandoff](../CompatibilityHandoff/README.md) tests that assumption against failed receipt writes. |
| `work`, `unsafeRead`, `unsafeSave` · `BeginRead`, `ReadDay`, `FinalHistoryCheck`, `CommitDay`, `RecordSample` | [Snapshot reads](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L806-L835) compare history across the read. [The final check and save](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L950-L963) are separate relative to an external writer. The candidate rejects a changed head at the read result or physical save and retries locally. Recording represents one permission-checked local effect. |

`NoSkippedImport` checks that every transaction at or below the durable cursor was inspected and the saved minimum covers it. `NoStaleRead` and `NoStaleSave` reject returning or committing across a v7 arrival. `CatchUp` requires a continuously running, permitted scanner to finish through the final physical commit. `LocalProgress` requires a read and edit when locally compatible and eligible, plus recording if Always remains granted. A requirement still only known remotely cannot affect that decision.

Only scheduled local scan, persistence, read, edit and recording steps have weak fairness. They must run when continuously enabled, including a local history check independent of observer delivery. No fairness applies to identity, push, relaunch, permission or remote delivery. There is at most one failed checkpoint save, expiration, permission loss and restart. The model assumes an available local scheduler, a stable transaction prefix or complete rescan, and no repeated disk failure. It excludes history deletion that defeats a full scan, simultaneous scanners, compatible write conflicts, external publication after an operation returns, GPS hardware and account enrollment. [StorePerformSerialization](../StorePerformSerialization/README.md) covers the unchanged single-instance gate.

## Inspected results

All cases enable type and deadlock checks. The last two deliberately negate target states. Safety failures and witnesses report partial counts.

| Configuration | Max commits | Generated / distinct / depth | Outcome |
| --- | ---: | ---: | --- |
| `Pinned.cfg` | 1 | 62,801 / 16,136 / 29 | Exhausted without error. |
| `PinnedSibling.cfg` | 2 | 328,541 / 77,224 / 32 | Exhausted without error. |
| `EndCursor.cfg` | 1 | 571 / 239 / 5 | `NoSkippedImport` failed. Capture zero, commit a v6 import, inspect the empty prefix and persist cursor one with no reviewed IDs. |
| `Adjacent.cfg` | 1 | 6,869 / 2,162 / 10 | `NoStaleSave` failed. A v7 import landed after the final history check and before save. |
| `UncheckedRead.cfg` | 1 | 2,815 / 963 / 8 | `NoStaleRead` failed. A v7 import landed after read admission and before the result returned. |
| `WaitForID.cfg` | 1 | 37,785 / 10,888 / — | `LocalProgress` failed. The compatible local scan finished. Identity stayed pending and the read never started. TLC reported stuttering without a depth. |
| `Offline.cfg` | 1 | 6,880 / 2,164 / 10 | Read, edit and authorized sample completed with identity held and a remote 7 still undelivered. |
| `Recovery.cfg` | 2 | 200,609 / 49,956 / 19 | Import 7, sibling 6, die before notification, relaunch, fail persistence, retry, expire and rebuild. Both IDs were covered and the floor remained 7. |

Compare [stalledIdentityPreventsColdLaunch](../../WhereUI/Tests/WhereCompatibilityModelTests.swift), [identityFailureDiffersFromVersionFailure](../../WhereCore/Tests/OfflineHandoffTests.swift), [readSnapshotRejectsCommitBeforeNotification](../../WhereCore/Tests/SwiftDataStoreTests.swift), [futureCommitBeforeSave](../../WhereCore/Tests/StoreRecordCompatibilityTests.swift) and the [history prefix and final-save probes](../../WhereCore/Tests/StoreRemoteChangeSourceTests.swift). The Swift prefix probe inserts a v7 row after inspection. TLC stopped on the earlier possible violation, an unreviewed v6 row. Both would be skipped by the same cursor rule. Recheck the mapping when changing transaction isolation or launch.

Run `./tla-check CompatibilityCheckpoint`. On 2026-12-18 all eight expectations matched. PlusCal 1.11 generated `.build/tla/runs/CompatibilityCheckpoint.oSgRKR/generated/CompatibilityCheckpoint.tla` with logs and `summary.json` beside the generated directory. TLC 2.19 (1.7.4, revision `5a47802`) ran on Temurin 21.0.8+9. The checker verified JAR SHA-256 `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`.
