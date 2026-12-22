# Can A’s offline edit reach B or disappear at handoff?

**Falsified** for a mirror that can retarget or purge its only copy after opening. Even checking A at the instant of opening leaves a later switch possible. A receipt alone also fails to preserve a withdrawal if the app dies before the write or the write fails.

**Verified for these model bounds and assumptions** for separate stores with a destination check at the physical effect, idempotent writes, account-bound queues and an independent durable withdrawal. **Inconclusive** for adoption. Neither the transport contract nor that withdrawal mechanism has been established. No CloudKit account participated.

This extends [CompatibilityLockout](../CompatibilityLockout/README.md) for [experiment A](../../../Plans/2026-12-18-where-offline-compatibility/02-protocol-evidence.md#experiment-a--local-access-and-handoff). The root runner translates one algorithm per manifest. Keeping these schedules separate preserves the original scope and GPS tests.

## Boundary

The [source baseline](https://github.com/kyleve/Stuff/tree/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where) is `aff98d4b1fe823ac375ac4be0dd84813a98813bb`. An established installation starts at v6 with one local A edit. One trial checks physical handoff. Another checks what an extension and a relaunched app can learn about withdrawal. Interleavings between the trials remain outside the model. The proposed branches describe guarantees an implementation would need.

| Model facts and labels | Source or proposed boundary |
| --- | --- |
| `switches`, `notified` · `SwitchAccount`, `ObserveSwitch` | The actual account can move A → B → A independently of [account notification](../../WhereCore/Sources/Compatibility/CloudKitDataCompatibilityTransport.swift#L135). One B notification may cancel the current attempt. Either switch can go unnoticed. |
| `attempts`, `current`, `captured`, `stage` · `BeginLookup`, `IdentityReturns`, `VersionReturns`, `CancelAttempt` | The coordinator [joins a current check](../../WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L91-L114) and [compares epochs after suspension](../../WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L227-L248). Launch, foreground, location wake, discovery, push and retry share this path. A lookup can fail, hang or return its old answer. A successful version reply represents compatible validation. Replacement may overlap a cancelled task. |
| `owners` · `ReleaseOwner`, `OpenStore`, `OpenReturns` | Owner zero is the local opening. [Bootstrap starts a detached open](../../WhereUI/Sources/Launch/WhereLaunch.swift#L304-L316) and [rechecks after return](../../WhereUI/Sources/Launch/WhereLaunch.swift#L471-L496). An opening counts until it returns and drains. [Both configurations select the same App Group](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L503-L523). Mirroring can queue work during open. Physical isolation by account is proposed. |
| `queued`, `cutoff` · `ResumeWork`, `RetireAuthorOrGeneration` | A [GPS sample](../../WhereCore/Sources/Location/LocationOutbox.swift#L5-L16) and [interrupted backup](../../WhereCore/Sources/Backup/BackupImportRecovery.swift#L4-L35) belong to A. Both accounts start at the same generation. Consuming or clearing either queue requires its own store. Reset or author removal invalidates the original work. |
| `effects`, `lost`, `foreign` · `QueueExport`, `PhysicalTransfer`, `TransferReturns` | Proposed explicit replay of a single edit ID. The service must atomically check destination and origin and deduplicate before applying the effect. A queued attempt may still commit after cancellation or death. Its callback cannot publish a grant. Mirror controls allow transfer to the current account or purge on a switch. |
| `remote`, `withdrawn`, `write`, `receipt`, `fence` · `RaiseRequirement`, `LearnBlock`, `SaveBlockedReceipt` | A remote v7 commit precedes local knowledge. Learning of B, restriction or v7 masks access in the proposed protocol. [Account invalidation](../../WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L190-L206) cancels before saving. [A higher version or lookup error](../../WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L241-L301) can try saving before publishing a block. Each schedule allows a crash or concurrent extension read before a durable replacement. The candidate assumes an independent durable bit visible to every reader at observation. |
| `life`, `extensionChecked`, `restartChecked` · `ReadExtensionGrant`, `Terminate`, `Restart`, `UseOfflineGrant` | [Share](../../WhereCore/Sources/Evidence/SharedEvidenceWriter.swift#L20-L45) and [widget](../../WhereCore/Sources/Compatibility/AppGroupDataAccess.swift#L70-L86) can reread the same old grant. A proposed offline launch can also reuse it. Today's [fallback](../../WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L286-L303) additionally needs a successful A lookup and failed version read. Termination drops process ownership while submitted work survives. |

The stale receipt and the never-withdrawn receipt are byte-identical after a failed write. Another best-effort write has the same gap. Without independently durable evidence or fresh validation there is no way to distinguish those launches. The proposed `fence` would need that independent guarantee even on disk failure. Adoption remains blocked.

## Checks and evidence

`TypeOK` and deadlock checking apply throughout. `OneOwner` counts retained openings. `NoForeignTransfer` includes consuming the other store’s queue. `NoRetiredAccess` checks obsolete authorization, withdrawal and replay across reset or removal. `KeepEdit` and `AtMostOnce` protect the edit against purge and duplicate delivery. The remaining flags record violations and the five reachability witnesses. No step has fairness. Parked gates can wait indefinitely. A delivered edit is a reachability result, with no eventual delivery claim.

All cases allow one termination and restart, one reset or removal, and one old edit. The bound is one or two attempts, including cancelled predecessors. A transfer represents the cross-account connection in either direction. The model does not implement a conflict resolver, cleanup algorithm, marker enrollment, GPS hardware, extension transaction internals or CloudKit. See [CompatibilityCheckpoint](../CompatibilityCheckpoint/README.md) for local progress.

| Configuration | Attempts | Generated / distinct / depth | Inspected outcome |
| --- | ---: | ---: | --- |
| `Isolated.cfg` | 1 | 15,089 / 4,201 / 18 | Exhausted without error. |
| `Overlap.cfg` | 2 | 278,323 / 72,279 / 27 | Exhausted without error. |
| `EarlyMirror.cfg` | 1 | 956 / 404 / 6 | `NoForeignTransfer` failed. Switch to B, hold identity, open A's mirror, transfer to B. |
| `SharedMirror.cfg` | 1 | 2,692 / 823 / 8 | `NoForeignTransfer` failed. Verify A, release local owner, open mirror, switch to B, transfer. |
| `Purge.cfg` | 1 | 2,692 / 823 / 8 | `KeepEdit` failed on the same schedule when cleanup erased the sole pending copy. |
| `NoDrain.cfg` | 1 | 424 / 194 / 5 | `OneOwner` failed when opening while owner zero was retained. |
| `StaleLookup.cfg` | 2 | 21,599 / 6,618 / 12 | `NoRetiredAccess` failed when A's obsolete result replaced B's decision. |
| `GenerationOnly.cfg` | 1 | 3,898 / 1,112 / 10 | `NoForeignTransfer` failed when B resumed A's GPS queue after restart. |
| `IgnoreReset.cfg` | 1 | 4,098 / 1,192 / 10 | `NoRetiredAccess` failed when reset crossed a queued export. |
| `DoubleApply.cfg` | 2 | 165,460 / 46,886 / 18 | `AtMostOnce` failed when the cancelled attempt and retry both committed. |
| `ReceiptExtension.cfg` | 1 | 57 / 36 / 3 | `NoRetiredAccess` failed when an extension read the old grant during a restriction. |
| `ReceiptRestart.cfg` | 1 | 529 / 233 / 5 | Same violation after termination before the write. |
| `FailedRestart.cfg` | 1 | 635 / 272 / 6 | Same violation after the write failed and the app restarted. |
| `LateLookup.cfg` | 2 | 16,384 / 4,926 / 11 | B was ready before A's obsolete reply was rejected. |
| `ReturnToA.cfg` | 2 | 242,707 / 65,669 / 22 | Restart on B, quarantine both queues, return to A, validate, resume both and deliver once. |
| `LateDelivery.cfg` | 1 | 4,108 / 1,197 / 10 | A's queued effect reached A after cancellation. |
| `Refusal.cfg` | 1 | 3,042 / 888 / 8 | Learn v7, fail the save, deny both extension and restart despite the old v6 grant. |
| `Removal.cfg` | 1 | 4,102 / 1,195 / 10 | Removal before physical delivery prevented replay. |

The last five configurations negate the named target states to expose traces. All failed invariants stop the search early. [OfflineHandoffTests](../../WhereCore/Tests/OfflineHandoffTests.swift) covers held identity, failed revocation, simulated destination binding, purge, duplicate replay and both sidecars. [WhereCompatibilityModelTests](../../WhereUI/Tests/WhereCompatibilityModelTests.swift) covers retirement across opening. [DeviceRecordingControllerTests](../../WhereCore/Tests/DeviceRecordingControllerTests.swift) covers removal and retired recording. The immediate cross-process read during a write and the crash before replacement are model schedules.

Run `./tla-check CompatibilityHandoff`. On 2026-12-18 all 18 expectations matched. PlusCal 1.11 generated `.build/tla/runs/CompatibilityHandoff.3iztGu/generated/CompatibilityHandoff.tla` with logs and `summary.json` beside the generated directory. TLC 2.19 (1.7.4, revision `5a47802`) ran on Temurin 21.0.8+9. The checker verified JAR SHA-256 `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`. Recheck correspondence and rerun when any boundary changes.
