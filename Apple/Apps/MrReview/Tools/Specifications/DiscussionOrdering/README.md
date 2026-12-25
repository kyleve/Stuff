# Can a late discussion response hide a saved draft?

A save and a refresh can overlap in different windows. The mini might finish the refresh first, even if the save started first. Once the device removes the queued copy, the latest accepted workspace must still contain the saved version.

## One failing order

TLC found the same loss with two different policies. At `cd8dbe633`, [CodeSession.swift](../../../MrReviewCore/Sources/CodeSession.swift) started the request at line 172, saved every reply at 177 and retired the queue entry at 309. [DiscussionSession.swift](../../../MrReviewCore/Sources/DiscussionSession.swift) used the same unconditional plan cache write at lines 13–15.

| Event | Last reply wins | Last request started wins | Latest mini snapshot wins |
| --- | --- | --- | --- |
| Start save 1, then read 2 | Queued | Queued | Queued |
| Mini captures read 2 before save 1 | Empty snapshot | Empty snapshot | Empty snapshot |
| Mini saves and returns 1 | Draft cached | Draft cached | Draft cached |
| Older read 2 returns | Empty cache | Empty cache | Draft cached |
| Device removes the acknowledged copy | Missing | Missing | Available |

`LostDraft` and `IssuedLoss` end with capture numbers (2, 1), request 2 installed, and neither copy on the device. `SaveLast` reaches the same reordered responses under the fix with request 1 retained. `Arrival` and `Issued` also roll back a plan with two reads and no save. The counters measure the order of complete snapshots. They make no claim about the freshness of GitHub itself.

## Correspondence

| Model | Implementation and atomic boundary |
| --- | --- |
| `writer`, `issued`, `pending` | One key, two or three independent requests. Writer 0 models plan reads. Other choices pick one private save. [DiscussionSession](../../../MrReviewCore/Sources/DiscussionSession.swift) and [CodeSession](../../../MrReviewCore/Sources/CodeSession.swift) register before waiting for the transport. |
| `serial`, `stamp`, `contents`, `onMini` | [Library.discussion](../../Sources/MrReviewServiceCore/Library.swift) and the [code workspace](../../Sources/MrReviewServiceCore/CodeReviewService.swift) stamp the result in the final actor turn. The scalar represents the ordering of the launch counter and sequence together. No other call interleaves between saving the private draft and capturing that response. |
| `waiting`, `failed` | A transport reply can arrive late, be lost, be cancelled or fail to commit. The model discards a failed callback without advancing the local order. A retry can occupy another read slot. It does not model a second draft save. |
| `admitted`, `saved`, `inCache`, `greatest` | [DeviceStore](../../../MrReviewCore/Sources/ReviewOutbox.swift) compares the stamp and commits synchronously in one actor turn. A superseded caller gets the winning snapshot. Only overlapping requests need ordering memory. `greatest` independently records the latest capture among successful callbacks. |
| `acknowledged`, `queued` | After a successful response, `drainCode` separately removes that version. A cache read and the overlay of pending edits share one device actor turn. `sawLate` records an older response arriving after a newer one. |

## Results

All cases check types and deadlocks. `NeverRollBack` checks the saved order. `NoVanishingDraft` checks that the queue or cache still has the edit. This is a safety check without fairness or a guarantee of eventual connectivity.

| Config | Requests | Generated / distinct | Depth | Result |
| --- | ---: | ---: | ---: | --- |
| Arrival | 2 | 94 / 72 | 7 | Falsified, rollback |
| LostDraft | 2 | 163 / 107 | 8 | Falsified, missing draft |
| Issued | 2 | 100 / 75 | 7 | Falsified, rollback |
| IssuedLoss | 2 | 163 / 107 | 8 | Falsified, missing draft |
| Two | 2 | 195 / 115 | 8 | Exhausted |
| Three | 3 | 3,279 / 1,456 | 11 | Exhausted |
| Late | 3 | 2,801 / 1,360 | 11 | Witness with a late response, failure and acknowledged save |
| SaveLast | 2 | 163 / 107 | 8 | Witness with the save captured second and delivered first |

**Capture order is verified for these model bounds and assumptions.** Witness configurations negate the desired reachability condition. The checker must find that exact violation. The model assumes a stable authorized key, numbered peers, an initially queued draft, atomic local transactions, no eviction or explicit deletion, and a single active mini. It excludes rollback of a restored backup, independently edited drafts, eventual UI refresh and access revocation. A superseded response after cache eviction fails closed. An older service without stamps retains legacy behavior until upgraded.

Run the [shared command](../README.md#reproduce-from-the-repository-root) with `name=DiscussionOrdering`. The pinned PlusCal 1.11 translator and TLC 2.19 used Temurin 21.0.8+9 and one worker. [SessionRecoveryTests](../../../MrReviewCore/Tests/SessionRecoveryTests.swift) pauses a response in each ordering and checks the returned value and offline copy. [ProgressTests](../../Tests/MrReviewServiceCoreTests/ProgressTests.swift) restarts a disposable service between captures.
