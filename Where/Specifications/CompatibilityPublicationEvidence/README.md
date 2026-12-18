# Can an eligible v7 publication be forgotten or bypassed?

A reader that receives only v6 cannot tell whether the publisher stopped there or v7 is late.
Even a correct first read of v6 does not cover a **later** v7 reset that reaches the reader before
its publication. The reader needs both a complete starting point and evidence attached to every
effect that changes interpretation. A deployment that precludes the old interpretation could
replace the latter guarantee.

[Experiment B and the disconnected edit](../../../Plans/2026-12-18-where-offline-compatibility/02-protocol-evidence.md)
at `aff98d4b1fe823ac375ac4be0dd84813a98813bb` define the proposals. The
[baseline](../CompatibilityPublication/README.md) keeps its fixed-eligibility protocol and full
conflict loop. This companion isolates the new v6/v7 questions in three scenarios. A pass in one
scenario says nothing about their composition. **CloudKit adoption remains inconclusive.**

## Correspondence and bounds

At two installations, the publication scenario has one writer and one fresh reader. At three,
writer 2 also proposes 6 or 7. Each writer proposes at most once against the initial v6 authority.
A starts with an anonymous legacy 6. B supplies a deliberately foreign publication for 7. The
reader starts without a receipt. Tokens identify an account, installation and requirement. Zero
means no evidence or no named author.

| Model | Source or proposal at the revision above |
| --- | --- |
| `Propose`, `Eligibility`, `writer`, `proposal`, `validRequest` | Launch, foreground, onboarding and retry share [coordinator verification](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where/WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L239-L283). [The permission lookup](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where/WhereUI/Sources/Model/WhereModel.swift#L96-L104) suspends. Admission here samples local consent, Always permission and registration before dispatch. Writer 1 can lose consent or permission even in flight. Writer 2 is a fixed eligible competitor until reset. |
| `Publish`, `Reply`, `committed`, `retained` | The service commits before acknowledgement or reply loss. `committed` remembers history for the assertions. `retained` is what a fresh read can find. The [conditional record](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where/WhereCore/Sources/Compatibility/CloudKitDataCompatibilityTransport.swift#L83-L130) compares the prior revision and retains an anonymous higher head. The proposed immutable set preserves every key. |
| `ChangeProfile`, `event` | One [removal or rename](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where/WhereCore/Sources/Devices/DeviceRecordingController.swift#L193-L242) of writer 1, or [account reset](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1054-L1088). A live maximum drops retired check-ins. A stale whole-profile replacement can clear the v7 field. Today's profile has no such field. The immutable candidate assumes the service rejects a pending write from a now retired registration. The current conditional record has no such atomic check. |
| `Import`, `received`, `known`, `repeatedLower` | Arbitrary order and duplicate delivery. Previously committed records can arrive late. A local maximum incorporates only A's evidence. |
| `FirstRead`, `atRead`, `snapshot`, `Accept`, `first`, `named` | The service takes a complete snapshot at one instant. `atRead` is the true history then. The later response is combined with any local arrivals. Only a unique v7 publisher in that snapshot can be named. A competing import or profile event suppresses the name. The decision is the floor even if that floor blocks history. |
| `ImportEffect`, `effect`, `UseHistory`, `use`, `EditOffline`, `localWrite` | A v7 effect arrives independently. A v6 reader checks its durable marker before use. A viewer upgraded offline to 7 with a verified v6 receipt can still make v6 edits under the proposal. [Today's receipt](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where/WhereCore/Sources/Compatibility/DataCompatibilityReceipt.swift#L73-L77) requires equality. |

**Empty account.** One applicant per run is selected among recorder 1, a viewer and, at three
installations, a demo. There is no initial profile or publication. This tests restricted enrollment
before opening history, which differs from [today's deferred choice](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where/WhereUI/Sources/Model/WhereModel.swift#L220-L230).

| Model | Required candidate boundary |
| --- | --- |
| `Identify`, `CheckContents`, `Register`, `applicant`, `setup`, `registered` | After verified identity and an authoritative empty read, permit only idempotent [registration](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where/WhereCore/Sources/Devices/DeviceRecordingController.swift#L391-L425). A failed save can retry. A committed registration survives death. |
| `Sample`, `Eligibility`, `Dispatch`, `consent`, `always`, `removed` | Only the registered recorder can send. Resample consent, permission and removal at dispatch. Later local changes cannot recall an admitted request. |
| `Cancel`, `Crash`, `Restart`, `Finish`, `Result`, `pending` | At most one outstanding request. A reset of local setup can race with a service failure or commit of v6. The service checks removal at commit. A stale callback cannot grant access. Acknowledgement or authoritative readback permits access. `invalidCommit`, `late`, `failed` and `lost` record the outcomes. |

**Disconnected change.** The two editors start with the same A/day identity and v6 shape.
Installation 3, when present, has an empty copy.

| Model | Source or proposal |
| --- | --- |
| `Disconnect`, `edits`, `copies` | Independent successful local saves. Phone 1 [edits or clears the day](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1858-L1912). Phone 2 saves a v7-only field. Both can pass [local transaction checks](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L950-L963). |
| `Reconnect`, `uploaded`, `remote` | After both local saves, either upload can commit first. Compare replacing a row, mixing fields, and retaining atomic immutable revisions. A tombstone represents a deletion. |
| `Deliver`, `observedFuture` | Each client independently receives any retained revision, including duplicates. Membership records which clients have received the intact v7 revision. |

## Checks and results

All cases check types and deadlocks. `OnlyEligiblePublisher` checks authorization **at dispatch**
and restricted setup. A conditional head can still accept a request after the writer retires.
For example, `Propose(1)` can precede removal by `ChangeProfile`, followed by `Publish(1)`.
That schedule is allowed by the model. The immutable candidate assumes a service that rejects
retired registrations at commit. The check does not establish that service guarantee. `KnownMinimumNeverFalls` compares retained evidence to committed history and local
knowledge to received evidence. `FreshReaderSafe` checks the first decision against the read
instant and rejects v6 use of later v7 effects. `AttributionHasEvidence` checks the named
account, version and unique publisher. `NoUnpublishedWrite` limits an offline edit to the
verified requirement. `NewerPayloadSurvives` requires the complete v7 revision to remain at the
service and on every client that has received it.

**Verified for these model bounds and assumptions.** Each passing case exhausted the queue.
Counts throughout are generated states / distinct states / depth.

| Design | Two installations | Three installations |
| --- | ---: | ---: |
| Conditional head with authoritative read and marked effects | `Conditional2.cfg` 34,769 / 7,296 / 15 | `Conditional3.cfg` 318,289 / 55,296 / 17 |
| Immutable publications with the same read and markers | `Immutable2.cfg` 41,953 / 7,488 / 15 | `Immutable3.cfg` 1,470,081 / 207,552 / 20 |
| Restricted enrollment | `Restricted2.cfg` 7,155 / 1,264 / 31 | `Restricted3.cfg` 7,416 / 1,320 / 31 |
| Immutable revisions with both upload orders | `Revisions2.cfg` 112 / 34 / 8 | `Revisions3.cfg` 492 / 94 / 10 |

**Falsified.** These three-installation controls stop at the first safety violation.

| Config | Property | Observed trace | Counts |
| --- | --- | --- | ---: |
| `BrokenLive.cfg` | `KnownMinimumNeverFalls` | Publish 7, remove its writer, retain only 6. | 593 / 237 / 4 |
| `BrokenProfile.cfg` | `KnownMinimumNeverFalls` | Publish 7, save a stale rename, retain only 6. | 595 / 239 / 4 |
| `BrokenPartial.cfg` | `FreshReaderSafe` | Import 6, commit 7, treat partial imports as complete and admit at 6. | 3,128 / 1,092 / 6 |
| `BrokenGuess.cfg` | `AttributionHasEvidence` | Receive B's 7 from device 1. A's device 2 publishes 7. Name 1 for A. | 5,333 / 1,742 / 6 |
| `BrokenUnmarked.cfg` | `FreshReaderSafe` | Verify 6, commit 7, read an unmarked v7 effect as v6 before the publication arrives. | 17,041 / 4,837 / 7 |
| `BrokenInstalled.cfg` | `NoUnpublishedWrite` | The viewer uses installed support for 7 to write beyond its verified 6. | 432 / 185 / 4 |
| `BrokenStalePermission.cfg` | `OnlyEligiblePublisher` | Sample Always, lose permission, dispatch and commit 6 anyway. | 803 / 213 / 10 |
| `BrokenReplace.cfg` | `NewerPayloadSurvives` | After 7, an unconditional v6 replacement erases it. TLC selected deletion first. | 17 / 14 / 5 |
| `BrokenDelete.cfg` | `NewerPayloadSurvives` | Force the delete branch. The v6 tombstone replaces 7. | 12 / 10 / 5 |
| `BrokenMixedPayload.cfg` | `NewerPayloadSurvives` | The v7 field arrives with minimum 6. | 13 / 11 / 5 |
| `BrokenMixedMinimum.cfg` | `NewerPayloadSurvives` | The v6 deletion carries minimum 7 and the v7 field is lost. | 13 / 11 / 5 |

Three-installation reachability checks deliberately violate the corresponding `No…` predicate.
These are witnesses, with partial counts like the controls above.

| Config | Reached | Counts |
| --- | --- | ---: |
| `Recovery.cfg` | Fail, retry, die, commit while dead, restart, verify by readback, lose the old reply. | 5,239 / 1,051 / 21 |
| `PayloadFirst.cfg` | The v7 effect is present while the reader still knows only 6. | 5,617 / 1,819 / 6 |
| `PublisherFirst.cfg` | After admission at 6, learn 7 before its effect arrives. | 5,615 / 1,818 / 6 |
| `DuplicateLower.cfg` | Commit and observe 7, then receive a later 6 twice. | 50,802 / 12,678 / 8 |
| `RetiredPublisher.cfg` | Commit 7, remove its writer, read 7 anonymously and lose the writer's reply. | 20,819 / 5,801 / 7 |
| `NamedPublisher.cfg` | A fresh reader can identify the only v7 publisher. | 2,191 / 785 / 5 |
| `Competition.cfg` | Two v7 publishers, one acknowledgement and one lost reply. Suppress attribution. | 115,879 / 26,239 / 9 |
| `OfflineEdit.cfg` | Read and edit at 6. Remote 7 remains unknown. | 16,060 / 4,631 / 7 |
| `Delivery.cfg` | Both editors and the clean reader collect the v6 tombstone and intact v7 revision. | 312 / 85 / 9 |

## How to use the evidence

[CompatibilityPublicationTests](../../WhereCore/Tests/CompatibilityPublicationTests.swift) covers
the partial read, mutable maximum, attribution, enrollment, upgraded viewer and permission race.
`permissionCanChangeDuringPublication` withdraws Always while a sampled status is pending
and, separately, after dispatch. `globalResetNeedsEvidenceWhenDeliveryIsReordered` injects
a valid reset with and without a v7 minimum on either side of publication delivery.
The changed meaning of the reset is hypothetical.
`disconnectedChangesNeedAtomicRevisions` explicitly checks stale edits and
deletes in both orders. `splitFieldsDefeatLocalValidation` injects both splits. A valid-looking
old minimum can send an unknown region through [lossy decoding](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L2806-L2814).

Require a complete, account-bound view of all retained publications at one service instant,
including concurrent changes during pagination, or an equivalent verifiable first-sync boundary.
A notification, quiet period or completed import cannot establish it. Subsequent effects need a
durable requirement checked before interpretation. Keep the conflicting revisions until explicit
resolution unless the transport can reject the conflicting upload before data loss.

No service guarantee, cross-account transfer, first-recorder race between two simultaneous
applicants, interrupted receipt write, name rendering, winner selection, or local transaction
isolation is proved here. Admission tests take a valid registration as input for established
writers. No fairness or progress is assumed. Network work may remain pending indefinitely.
These checks use no state constraints or symmetry reduction. Recheck the mapping after source
or proposal changes.

```sh
./tla-check --list
./tla-check CompatibilityPublication
./tla-check CompatibilityPublicationEvidence
```

December 18, 2026. Both manifests discovered. PlusCal 1.11 translated the isolated copy.
The final run retained `generated/CompatibilityPublicationEvidence.tla`, `logs/` and
`summary.json` under `.build/tla/runs/CompatibilityPublicationEvidence.QysmMW/`.
The checker used Temurin 21.0.8+9 and tla2tools 1.7.4 (TLC 2.19, revision `5a47802`).
The pinned jar SHA-256 was `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`.
The run supersedes an initial pass before splitting enrollment steps and tightening controls.
