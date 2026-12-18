# Can a delayed scan change a replacement's decision?

A v6 phone finishes inspecting its store. Before that result reaches launch, a new
opening of the same account finds a day that requires v7. The first result must
never open the second store. Reversing the verdicts matters too. The old failure
must never retire a compatible replacement.

**Verified for these model bounds and assumptions** for a full local scan with
a decision tied to the opening and inspection attempt. **Falsified** for
accepting a retired result, checking only the opening, checking only the latest
save, trusting a retained session or waiting for identity.

This companion to [CompatibilityCheckpoint](../CompatibilityCheckpoint/README.md)
checks [Phase 03](../../../Plans/2026-12-18-where-offline-compatibility/03-offline-launch.md)
at [plan revision 3c1f36e55](https://github.com/kyleve/Stuff/commit/3c1f36e55af4a1e4e488e918e694c5e83427ac46).
It models the isolated fixture. Every inspection starts from the local records.
The earlier model studies a durable cursor and conditional commits separately.

## Boundary

One verified test installation has a v6 account minimum and no evidence of a
switch. There are one or two openings in sequence, with at most one controlled
import overall. Each snapshot has two active days. One requires 6 or 7 and the
one selected by the latest-save control requires 6. An import can introduce 7.
Identity can stay pending for the entire run. A cancelled attempt can still
return a successful scan or a block.

The fixture owns the only writer. It suspends access, commits the synthetic
import and then signals a rescan. No other refresh runs between suspension
and that commit. The checker can delay an earlier result across all three
steps. It can also replace the opening while the old result is outstanding.

| Model facts and actions | Source boundary |
| --- | --- |
| `identity` · `TemporaryFailure` | The [test transport](../../WhereUI/Tests/Support/CompatibilityLaunchSupport.swift) holds one ID request. A transient failure also leaves the installation eligible for local work. No transfer or version publication is modeled. |
| `opening`, `attempt` · `ReplaceOpening` | [DataCompatibilityCoordinator.enableLocalInspection](../../WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift) retires the previous inspection. Ordinals stand for owner and attempt identities on the same account. Replacement here requires no installed session. |
| `delivery` · `SuspendAccess`, `FinishImport` | [`prepareLocalImport`](../../WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift) pauses ingestion before `suspendLocalAccess` invalidates the attempt. The retained session cannot use the store. After the [scripted import](../../WhereCore/Sources/Persistence/SwiftDataStore.swift), `rescanLocalImport` starts a task that can finish even if observation stops. |
| `history`, `pending` · `Inspect` | [SwiftDataStore.inspectCompatibility](../../WhereCore/Sources/Persistence/SwiftDataStore.swift) checks the resolved generation and [relevant families](../../WhereCore/Sources/Persistence/CheckedRecordContext.swift) under the exclusive operation. Model a stable snapshot at the end of the check. Its result can still be in transit back to the coordinator. |
| `decision`, `late` · `PublishDecision`, `ReturnRetired` | [LocalStoreInspection.inspect](../../WhereCore/Sources/Compatibility/LocalStoreInspection.swift) rechecks its attempt after suspension. Activation and publication to the current owner have no intervening main-actor wait. `decision` represents effective local access, including a suspended permit. `late` witnesses discarding a contrary verdict after replacement. |
| `session` · `StartSession`, `RetireSession` | [Launch](../../WhereUI/Sources/Launch/WhereLaunchSteps.swift) and [scope resolution](../../WhereUI/Sources/Model/WhereModel.swift) must still have access at session start. A confirmed block revokes access before [teardown](../../WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift) releases the session. |
| `used`, `refused` · `UseSession` | One call reaches the mutex-protected `LocalStoreAccess.capture` check. Record its attempt if permitted, or witness refusal between a finished scan and its return. |
| `Park` | Intentional stuttering when work is complete or the broken launch is waiting for identity. |

`OnlyCurrentDecision` requires both identities to match. `FullHistory` requires
every active day to be supported before granting access. `NoUseWhileSuspended`
forbids a local operation on the retained session without a current grant.
`LocalProgress` requires the final compatible opening to permit use or the final
incompatible one to block and release any session. Only the finite local
import, inspection, current result, launch, local request and retirement
actions have weak fairness. They assume local tasks and the controlled store
make progress when continuously enabled. Identity, replacement, new imports
and obsolete callbacks have no fairness.

The model assumes a valid binding and a stable local snapshot. It excludes
account switches, open failures, corrupt metadata, disk retries and work
already past the permission check. It cannot guarantee a physical save,
a GPS fix or an extension result. [The on-disk tests](../../WhereCore/Tests/StoreRemoteChangeSourceTests.swift)
exercise commits during inspection and the unresolved competing save.

## Checked schedules

Run `./tla-check CompatibilityLocalInspection`. Every configuration checks
`TypeOK`, safety, progress and deadlocks. Counts for the five broken controls
and four deliberately negated witnesses are partial.

| Configuration | Opening limit | Generated / distinct / depth | Observed result |
| --- | ---: | ---: | --- |
| `Guarded.cfg` | 1 | 233 / 112 / 12 | Exhausted without error. |
| `Replacement.cfg` | 2 | 1,824 / 692 / 16 | Exhausted without error. |
| `AcceptRetired.cfg` | 2 | 86 / 55 / 4 | `OnlyCurrentDecision` failed. Opening 1 returned v6 after replacement by 2, before 2 published anything. |
| `OpeningOnly.cfg` | 1 | 36 / 27 / 4 | `OnlyCurrentDecision` failed. An import suspended attempt 1 and the same opening accepted its old v6 result. |
| `LatestOnly.cfg` | 1 | 24 / 18 / 3 | `FullHistory` failed. A latest v6 save hid an earlier v7 day. |
| `TrustSession.cfg` | 1 | 99 / 55 / 6 | `NoUseWhileSuspended` failed. The session allowed a call while the import was applying. |
| `WaitForID.cfg` | 2 | 1,264 / 495 / — | `LocalProgress` failed. The replacement chose v6 but launch stuttered awaiting identity. |
| `LateSuccess.cfg` | 2 | 356 / 163 / 6 | The old v6 grant arrived after the replacement's v7 block and was discarded. |
| `LateFailure.cfg` | 2 | 824 / 336 / 8 | The old v7 failure arrived after the replacement's v6 grant. Local use succeeded with identity pending. |
| `Resume.cfg` | 1 | 199 / 101 / 10 | A suspended call was refused, then the v6 rescan allowed use on the same session. |
| `Retire.cfg` | 1 | 201 / 102 / 10 | A suspended call was refused, then the v7 rescan led to session release. |

Compare the [Core replacement and same-opening tests](../../WhereCore/Tests/OfflineHandoffTests.swift),
the [family checks](../../WhereCore/Tests/StoreRecordCompatibilityTests.swift)
and the [launch, reactivation and held-import tests](../../WhereUI/Tests/WhereCompatibilityModelTests.swift).
The shipping cold-launch control continues to wait for identity. The Swift
tests also send a sample before the observer reacts and stop observation
during inspection. Pausing ingestion keeps that sample out of the retry
queue. Only a compatible result with current authorization resumes recording.

## Related checks

On December 18, 2026, `./tla-check --list` discovered this model. PlusCal 1.11
generated `.build/tla/runs/CompatibilityLocalInspection.gycBsD/generated/CompatibilityLocalInspection.tla`.
TLC 2.19 (tla2tools 1.7.4, revision `5a47802`) ran on Temurin 21.0.8+9. The
checker verified JAR SHA-256 `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`.
Each retained run includes its logs and `summary.json`.

All 65 related expectations matched their earlier results, including state
counts and depths. Run `./tla-check` with each linked concern name. The
separate schedules leave the production handoff unresolved.

| Concern | Cases | What remains distinct |
| --- | ---: | --- |
| [CompatibilityCheckpoint](../CompatibilityCheckpoint/README.md) | 8 | The offline witness completed a read, edit and sample with a remote v7 still undelivered. Waiting for identity stalled. A v7 commit after read admission or the final save check still broke the unchecked variants. |
| [CompatibilityRefresh](../CompatibilityRefresh/README.md) | 15 | Production joins pending verification before reuse. That path assumes verification returns for its progress check. |
| [CompatibilityLockout](../CompatibilityLockout/README.md) | 22 | Production opening identity, cancellation, scope retirement and GPS shutdown remain distinct from deciding a local scan. |
| [CompatibilityHandoff](../CompatibilityHandoff/README.md) | 18 | Account switching, durable withdrawal and transfer at commit require separate guarantees. |
| [StorePerformSerialization](../StorePerformSerialization/README.md) | 2 | One store serializes its own outer operations. A second container can still write independently. |
