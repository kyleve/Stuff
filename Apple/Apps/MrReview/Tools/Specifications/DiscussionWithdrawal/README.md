# Can a sync pass send a comment after the owner returns it to drafts?

A phone has two sends for the same plan. A is ready for retry. The mini definitively refused B, so the owner can withdraw B while the phone waits for A. The safety boundary is the call to the transport. Once withdrawal commits, that operation must never start another request.

## Counterexample

**Falsified** for `Mixed` in Mac build 51 (`16ebfe8e0`). The old loop in [DiscussionSession.swift](../../../MrReviewCore/Sources/DiscussionSession.swift) line 160 captured *all* sends but checked the latest refusal dictionary separately on each iteration. Both an eligible send and a removed send lack an entry in that dictionary.

| TLC state | Event | Durable A, B | Remaining captured sends |
| --- | --- | --- | --- |
| 1 | Start with A eligible and B refused. | Ready, Refused | None |
| 2 | `BeginPass` captures A and B, then calls the transport for A at lines 160–166. | Ready, Refused | B |
| 3 | `Response` returns A's receipt. The session awaits a device transaction at lines 168–171. | Ready, Refused | B |
| 4 | `Edit` commits B's withdrawal first. [ReviewOutbox.swift](../../../MrReviewCore/Sources/ReviewOutbox.swift) lines 105–120 remove the send and its refusal together. | Ready, Withdrawn | B |
| 5 | `Commit` saves A's receipt against the latest outbox at lines 122–135 and 185–207. | Saved, Withdrawn | B |
| 6 | `PublishDelivery` publishes both changes at DiscussionSession lines 138–140. Line 160 now finds no refusal for B and dispatches it. | Saved, Withdrawn | None |

The failure needs no late publication from the withdrawing window. A's own commit can expose the withdrawal. The transport could accept B after a change on the mini.

**Verified for these model bounds and assumptions** for the `Eligible` design. Capture only `ReviewOutbox.readyToSend` once per pass. A refused send stays outside this snapshot even if another window explicitly retries it. A subsequent pass can include that retry. A ready send cannot be withdrawn until its own definitive refusal, by which point the drain has already visited it.

## Source correspondence

| [PlusCal](DiscussionWithdrawal.tla) | Client boundary |
| --- | --- |
| `BeginPass`, `pass` | [ReviewSession.checkForChanges](../../../MrReviewCore/Sources/ReviewSession.swift) serializes inventory pulls from foreground checks, manual refresh, socket hints and local edits. Each call to `synchronizeDiscussion` visits this review once. |
| `Capture`, `Dispatch`, `remaining`, `active` | Operation numbers preserve queue order and identity. Capture and first dispatch run on the main actor without an intervening await. Each subsequent dispatch uses the unvisited tail. Zero means no active request. |
| `Response`, `phase`, `StopPass` | A receipt or definitive refusal can be delayed. A lost request, lost reply or cancelled wait ends this pass with the same operation ready. An unknown outcome cannot authorize withdrawal. |
| `Edit`, `Commit`, `snapshots` | `retryPending` and `discardPending` from any window may race the drain. Each successful `DeviceStore.edit` appends one model snapshot. Only the latest is durable. A failed delivery transaction ends this pass. A failed or repeated editor action that cannot change the queue is omitted. |
| `PublishEdit`, `PublishDelivery`, `published`, `callback` | Store commits and main actor callbacks are separate. A callback can advance the visible sequence past earlier writes. A late callback cannot roll it back. The drain must resume from its own callback before advancing. |
| `withdrewDuringSend`, `interrupted` | Checker history for the two witnesses. Neither affects client decisions. |

## Checks and bounds

All cases check `TypeOK`, `NoDispatchAfterWithdrawal`, `OnlyReadySends` and deadlocks. The second safety check requires a durable ready send for every request, even after an interruption. The two witness configurations negate reachable outcomes so the [manifest](manifest.json) requires each named violation.

| Configuration | Operations × passes | Generated / distinct states | Depth | Result |
| --- | ---: | ---: | ---: | --- |
| Mixed.cfg | 2 × 1 | 109 / 76 | 6 | Violated `NoDispatchAfterWithdrawal` |
| Eligible.cfg | 2 × 1 | 812 / 393 | 14 | Exhausted cleanly |
| Repeated.cfg | 2 × 2 | 7,354 / 3,560 | 25 | Exhausted cleanly |
| Three.cfg | 3 × 2 | 1,281,094 / 538,410 | 34 | Exhausted cleanly |
| WithdrawalWitness.cfg | 2 × 1 | 140 / 94 | 6 | `NoWithdrawalWitness` violated as expected |
| RetryWitness.cfg | 2 × 2 | 1,987 / 1,082 | 13 | `NoRetryWitness` violated as expected |

In `WithdrawalWitness`, B's withdrawal commits while A is still awaiting its reply. A succeeds, the session publishes both changes and the pass ends without starting B. The corresponding [session regression](../../../MrReviewCore/Tests/SessionRecoveryTests.swift) is `withdrawingARefusedSendDuringAnotherDeliveryNeverPostsIt`. In `RetryWitness`, A's first request is interrupted, the owner explicitly retries B, then the next pass confirms A and B in order.

The queue starts with one ready operation and one or two refused ones. The pairing, plan access and store generation stay valid. The owner can retry or withdraw a visible refusal only while it is still refused in storage. New submissions, identity reuse, device restart, draft contents and service deduplication are outside the model. A cancelled wait leaves the remote outcome unknown. There is no fairness assumption, state constraint or guarantee of eventual delivery. `Rest` allows stuttering when the bounded passes and callbacks have finished.

Follow the [shared command](../README.md#reproduce-from-the-repository-root) with `name=DiscussionWithdrawal`. PlusCal 1.11 translated the isolated copy. TLC 2.19 from TLA+ Tools 1.7.4 used one worker and Temurin 21.0.8+9. The verified JAR SHA-256 was `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`. This run retained `.build/tla/runs/DiscussionWithdrawal.XkCPrW/generated/DiscussionWithdrawal.tla` and the corresponding traces under `logs/`.
