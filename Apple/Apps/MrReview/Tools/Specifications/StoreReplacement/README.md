# Can an old upload cross a reset?

A phone can reset while offline. The mini may already have accepted a reply, or the network may still be carrying the request. The meaningful boundary on the mini is when it commits the new identity. Work accepted before that boundary still needs reconciliation. Afterward a delayed upload carrying either retired identifier must fail.

**Verified for these model bounds and assumptions.** One grant stays valid. The checked protocol rejects stale uploads and keeps a retry available if an acknowledgement disappears. Three deliberately weaker alternatives are falsified below. See the [separate inbox check](../InboxPublication/README.md) for callbacks on the phone.

## What a turn represents

This model covers the [phase 06 protocol](../../../../../../Plans/2026-12-06-plan-review/06-api.md) on top of `16a6d1442`. Each PlusCal turn chooses one event. Distinct integers represent fresh UUIDs. Their order is used only to detect rollback.

| State | Implementation boundary |
| --- | --- |
| `service`, `accepted` | The mini commits a service replacement while stopped or a device replacement under the installation owner. A delayed request can still arrive. A retry can confirm the same transition. An older transition cannot install its successor again. |
| `known`, `pending`, `issued` | [Keychain pairing](../../../MrReviewCore/Sources/Pairing.swift) retains the predecessor and intended device replacement. Relaunch preserves them. A second offline reset reuses an unfinished transition because no ordinary operation can yet use that new identity. |
| `sent`, `replies`, `lost`, `repeated`, `recovered` | [Generation exchange](../../../API/Sources/MrReviewAPI/Pairing.swift). Messages may be delayed or repeated. Losing the reply does not roll back the mini. Completion must still own the pending transition. The last three flags identify a recovery trace. |
| `observed`, `ready` | Successful validation of a fresh authorized snapshot before the client resumes. We combine reads that cannot authorize a write. The mini can replace its store again independently of client knowledge. |
| `stage`, `uploadDevice`, `uploadStore` | One operation keeps its original IDs. Upload may span reset. The [service](../../Sources/MrReviewServiceCore/Listener.swift) checks after receiving the body, then excludes replacement throughout dispatch. We combine internal awaits while that exclusion holds. A stopped service cannot have an active dispatch. |
| `committed`, `staleEffect`, `rolledBack` | Witnesses for an accepted effect, an effect admitted under retired identities and an old device transition undoing a newer one. |

One service replacement, one upload and up to two distinct device replacements suffice to exercise both stale directions. Repeated resets while pending can coalesce without a bound on retries. The single writer must keep a pending transition durable, serialize local replacement and protect acknowledgements from obsolete callbacks. A failed save before commit leaves the old identity authoritative. Interruption afterward is equivalent to losing the reply. An invalid or busy request with no effect can wait and retry. The model checks no deadlocks, including an explicit idle state. It assumes no fairness and makes no eventual delivery claim. It does not cover malicious credentials, filesystem corruption, backup restoration, GitHub receipts, the exact order of UI saves or effects already accepted by external systems.

## Results

| Config | Generated / distinct | Depth | Outcome |
| --- | ---: | ---: | --- |
| One | 904 / 246 | 14 | Exhausted with one replacement |
| Two | 3,292 / 795 | 18 | Exhausted with two replacements |
| UncheckedUpload | 72 / 31 | 5 | NoStaleEffect fails when the mini accepts an old store after reset |
| UncheckedReplacement | 463 / 130 | 9 | NoRollback fails when retrying 1 → 2 undoes 2 → 3 |
| LostPredecessor | 55 / 29 | 5 | CanResume fails when the phone abandons 1 → 2 for 1 → 3 and the first request arrives late |
| Recovered | 1,585 / 450 | 13 | Witness reached. The mini accepts 1 → 2, the reply is lost, a second reset retains the request, retry succeeds and a fresh upload commits after the service also resets |

The first two searches check types and all three safety properties. The other searches stop at the named counterexample or witness. In particular, checking only that the token is still valid would miss the stale upload.

## Implementation checks

- [Device replacement](../../Sources/MrReviewServiceCore/DeviceGenerations.swift) compares the grant under the library actor, excludes replacement while a dispatch holds that grant and rechecks before returning. [Generation tests](../../Tests/MrReviewServiceCoreTests/GenerationTests.swift) hold dispatch across replacement and try obsolete transitions.
- The [process test](../../Tests/discussion_transport.rb) delays a real upload body past device replacement. It also retries the same transition after restart. [Service reset](../../Sources/MrReviewServiceCore/Checkpoints.swift) commits the replacement identifier with the new snapshot reference under exclusive ownership.
- [Session recovery tests](../../../MrReviewCore/Tests/SessionRecoveryTests.swift) interrupt acknowledgement, reset offline a second time and retry from persisted state. The matching pending ID survives. The [session](../../../MrReviewCore/Sources/ReviewSession.swift) checks local ownership across suspension and requires a fresh snapshot before resuming.

## Reproduce

Use the [pinned JDK, jar and checksum](../InboxPublication/README.md#reproduce-from-the-repository-root). From the repository root, with the verified jar at the absolute path in `jar` and Temurin 21.0.8+9 on PATH, run the following. PlusCal 1.11 translates a disposable copy. TLC 2.19 runs with one worker. Logs and the generated module stay under the printed directory.

```sh
set -eu
run=$(mktemp -d "$PWD/.build/tla/runs/replacement.XXXXXX")
echo "$run"
cp Apple/Apps/MrReview/Tools/Specifications/StoreReplacement/*.{tla,cfg} "$run"
cd "$run"
java -cp "$jar" pcal.trans -nocfg -unixEOL StoreReplacement
for model in One Two UncheckedUpload UncheckedReplacement LostPredecessor Recovered; do
  status=0
  java -XX:+UseParallelGC -Xmx1g -jar "$jar" -workers 1 -difftrace \
    -metadir "$model.states" -config "$model.cfg" StoreReplacement > "$model.log" 2>&1 || status=$?
  case "$model" in
    One|Two) test "$status" = 0 ;;
    UncheckedUpload) grep -F 'Invariant NoStaleEffect is violated.' "$model.log" ;;
    UncheckedReplacement) grep -F 'Invariant NoRollback is violated.' "$model.log" ;;
    LostPredecessor) grep -F 'Invariant CanResume is violated.' "$model.log" ;;
    Recovered) grep -F 'Invariant NoRecoveryWitness is violated.' "$model.log" ;;
  esac
  grep 'states generated' "$model.log"
done
```
