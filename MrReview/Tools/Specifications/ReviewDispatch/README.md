# When can a review write be retried?

Can a caller stop during GitHub preflight without stranding a write, while a repeated request after a lost reply still avoids a second mutation?

**Verified for these model bounds and assumptions** for `commitAndDispatch`. The final cancellation check determines whether the caller can stop the handoff. A cancellation request arriving immediately after that check can race with the synchronous save. Once the intent is durable, even a restart before the worker runs leaves a hold. The same journal could also mean GitHub already accepted the mutation and the reply disappeared.

## Source correspondence

The [delivery protocol](../../CodeDelivery.md) puts the final check before the save. The [service](../../Sources/MrReviewServiceCore/CodeReviewService.swift) at commit `6f2575093` checks cancellation at line 331, saves at 335 and hands off at 337. The `SaveFirst` control restores the order at commit `d4d4c6666`.

| Model | Source boundary |
| --- | --- |
| `Admit`, `kind`, `attempt`, `previous` | [Listener](../../Sources/MrReviewServiceCore/Listener.swift) calls `Library.code`. One call holds [the account, repository and PR lane](../../Sources/MrReviewServiceCore/RetiredDelivery.swift). Start after authorization of one selected step. Each call reuses the same operation and, for an add, the same draft version. `previous` records its initial journal for comparison. |
| `phase`, `TargetsReturn`, `FeedbackReturns` | `deliver` awaits target verification and a fresh discussion. Resolve or reopen only awaits the discussion and skips an existing action. [Preparation](../../Sources/MrReviewServiceCore/CodeSubmission.swift) changes a local copy. A read can fail. A repeated request for a held or completed step cannot produce that write again. |
| `Cancel`, `cancelled`, `FinalCheck` | A caller can cancel independently. Only the last `Task.checkCancellation()` can stop this prepared write. The actor checks the original source and active operation in the same turn. `cancelledInRead` and `retriedCancellation` identify cancellation during feedback and a subsequent call. |
| `SaveIntent`, `journal` | `saveCode` atomically changes an eligible step (ready, pending or absent thread action) to a held intent. A failed save preserves the earlier stage. No actor suspension separates the check and save. A crash or external cancellation can still occur between them. |
| `Enqueue`, `dispatched`, `Perform`, `sent` | [PullWork.run](../../Sources/MrReviewServiceCore/PullReader.swift) enqueues a closure. [GitHubDiscussion.perform](../../Sources/MrReviewServiceCore/GitHubDelivery.swift) can fail locally or invoke the transport once. Neither repeats the caller check. |
| `RemoteOutcome`, `Response` | Each sent call can be applied or refused, even after timeout or restart. `applied` and `refused` track GitHub separately from `acknowledged` at the callback. A reply can be lost after an effect (`lostReply`). |
| `SaveAcknowledgement` | `accept` and a successful save advance create or add. A failed save leaves the hold. Submit and thread actions need a further read. This model ends before [receipt recovery](../ReviewReceiptRecovery/README.md). |
| `Crash`, `Restart`, `Idle` | Restart loses the caller and queued work. Only the journal guides retries. The checker retains event history and whether the service restarted with a hold (`restartedHeld`). Idle permits stuttering after the final call and remote outcome. |

## Checks and results

Each run considers all four kinds for one logical step. The current cases set both switches false. They check every variable (`TypeOK`), preservation of the prior stage on observed cancellation (`CancellationKeepsStep`), cancellation during create preflight (`CreatePreflightSafe`), a saved intent before dispatch (`IntentBeforeDispatch`), at most one dispatch and effect (`NoReplay`, `NoDuplicateEffect`) and acknowledgement before advancement (`AdvanceNeedsAck`).

| Configuration | Generated / distinct | Depth | Observed outcome |
| --- | ---: | ---: | --- |
| One.cfg | 510 / 237 | 13 | One call exhausted |
| Two.cfg | 2,861 / 1,295 | 18 | Two calls exhausted |
| Three.cfg | 6,512 / 2,899 | 20 | Three calls exhausted |
| SaveBeforeCheck.cfg | 211 / 123 | 6 | `CancellationKeepsStep` fails for a thread action |
| CancelledCreate.cfg | 239 / 138 | 7 | `CreatePreflightSafe` fails for review creation |
| ReplayUnknown.cfg | 1,985 / 1,017 | 14 | `NoReplay` fails after a worker fails locally and retry enqueues the add again |
| RepeatMutation.cfg | 3,238 / 1,473 | 18 | `NoDuplicateEffect` fails after the first add succeeds, its reply is lost and the repeated add also succeeds |
| RetryAfterCancel.cfg | 2,624 / 1,239 | 16 | Witness. The caller cancels during feedback. Only the second call creates the review and saves the ID |
| LateCancellation.cfg | 1,133 / 634 | 12 | Witness. Cancellation arrives after the check but before save. The worker adds the comment and the service saves its ID |
| UnsentHold.cfg | 780 / 450 | 11 | Witness. Crash after commit, before dispatch. Restart blocks another create |
| LostReplyHold.cfg | 2,248 / 1,113 | 15 | Witness. GitHub creates the review. Its reply is lost. Restart blocks another create |

**Falsified** for the original ordering. In `CodeReviewService.swift` at `d4d4c6666`, a thread action is prepared at line 274. Cancellation arrives, line 277 saves uncertainty, then lines 279 and 301 stop dispatch. For create, cancellation arrives while line 327 awaits feedback. Lines 331–334 prepare and save the hold before lines 338 and 301 stop dispatch. Both leave zero worker calls. [CodePreflightTests](../../Tests/MrReviewServiceCoreTests/CodePreflightTests.swift) suspends that read and checks the ready stage, intact draft and zero writes after cancellation.

**Falsified** for the hypothetical `ReplayUnknown` policy that treats a held add as eligible. The second check deliberately continues past the repeated dispatch to expose the duplicate remote effect. [GitHubDiscussionTests](../../Tests/MrReviewServiceCoreTests/GitHubDiscussionTests.swift) drops replies for create, add and submit and counts mutations after restart.

Controls and negated witnesses use up to two calls. The [manifest](manifest.json) requires each named failure. All three current searches exhausted without deadlock or invariant violation. There is no fairness assumption or eventual delivery claim. We assume a stable authorized lane, atomic storage and one transport attempt per worker. This excludes competing identities, other operation IDs, multi-step membership changes, storage corruption and retries inside the transport. Changes to these boundaries require remapping and rerunning the checks.

Follow the [shared instructions](../README.md) with `ReviewDispatch`. PlusCal 1.11 translated the isolated copy. TLC 2.19 from tla2tools 1.7.4 ran with one worker on Temurin 21.0.8+9. The run directory retains `generated/ReviewDispatch.tla`, logs and state counts.
