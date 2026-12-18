# Can separate checks prove a whole review was published?

A review has two comments. GitHub shows the exact text of A today and B tomorrow, after someone edits A. Can the mini retire both matching draft versions and release the hold without losing either receipt?

**Verified for these model bounds and assumptions** for `Accumulate` at commit `6f2575093`. A saved receipt records that a version was published. The current discussion can still differ from the preview. The [delivery guide](../../CodeDelivery.md#recovery) explains what the owner sees.

## The same two reads under three policies

These are the ending states of the three `Trace` cases. The first complete read matches only A. The second matches only B. Both journal saves succeed.

| Policy | Receipts after first save | Receipts after second save | Drafts left | Hold |
| --- | --- | --- | --- | --- |
| Freeze | A | A | B | Kept |
| Replace | A | B | None | Kept |
| Accumulate | A | A and B | None | Released |

**Falsified** for `Freeze` at `d4d4c6666`. In `CodeSubmission.swift` lines 107–118, the first completed review supplies any matches. Line 131 marks it submitted even with missing proof. The next explicit check reads feedback at `CodeReviewService.swift` lines 235–242, but `reconcile` returns at `CodeSubmission.swift` line 78. Even a single draft can remain held after its exact comment becomes visible again.

**Falsified** for the hypothetical `Replace` policy. It keeps only the latest matches. A later edit can erase the receipt that justified retiring A. With both drafts gone, the journal still claims a receipt is missing.

## Source correspondence

The [model](ReviewReceiptRecovery.tla) starts after GitHub has finished one review. The mini knows the review ID and one distinct comment ID per selected version, but has yet to commit publication evidence. The version numbers stand for fixed identities.

| State or transition in `Turn` | Implementation at `6f2575093` |
| --- | --- |
| `attempts`, `phase` | [The service](../../Sources/MrReviewServiceCore/CodeReviewService.swift) reads feedback during delivery through `prepare` or on explicit `.reconcile`. [Local recovery](../../Sources/MrReviewServiceCore/RetiredDelivery.swift) can check a retired registration. The account, repository and PR lane serializes these paths across the read. A later check requires a new call. |
| `matching` | A complete read of the same finished review can match any subset, including none. [CodeSubmission.verified](../../Sources/MrReviewServiceCore/CodeSubmission.swift) checks authorship, IDs, exact body bytes, submitted state and thread placement. The model takes those decisions as input. |
| `submitted`, `confirmed`, `NextEvidence` | `observePublication` at lines 139–170 keeps already published receipts and adds new matches. The operation remains closed to writes. `confirmed` contains only versions with publication proof. |
| `drafts`, `Held` | `consumePublished` removes the matching versions. [CodeSubmission.holdsDrafts](../../../API/Sources/MrReviewAPI/CodeDiscussion.swift) keeps the hold until every known receipt is published. `saveCode` makes the journal and removals durable together. |
| `failedRead`, `failedSave` | A failed read or interruption before commit leaves the previous durable state intact. The flags record failures while held. Work can retry from that state. |
| `proved`, `allAtOnce` | Independent checker history collects every exact match on a successful commit and records whether one such read matched all versions. These facts never guide service decisions. |

## Checks and results

`TypeOK` checks the state domains. `OnlyProvenVersionsRetire` and `NoInventedReceipts` require proof for every removal and saved publication. `AllEvidenceKept` requires every proven version to retain its receipt. `CompleteEvidenceReleasesHold` requires the hold and all selected drafts to be gone once the combined evidence covers the selection.

| Configuration | Versions / max reads | Generated / distinct | Depth | Observed outcome |
| --- | ---: | ---: | ---: | --- |
| FreezeOne.cfg | 1 / 2 | 39 / 30 | 7 | No match, then A. `AllEvidenceKept` fails |
| FreezeTwo.cfg | 2 / 3 | 73 / 58 | 7 | No match, then A. `AllEvidenceKept` fails |
| ReplaceTwo.cfg | 2 / 3 | 80 / 61 | 7 | A, then no match. `AllEvidenceKept` fails |
| AccumulateOne.cfg | 1 / 2 | 50 / 29 | 7 | Exhausted |
| AccumulateTwo.cfg | 2 / 3 | 345 / 160 | 10 | Exhausted |
| AccumulateThree.cfg | 3 / 4 | 2,042 / 809 | 13 | Exhausted |
| TraceFreeze.cfg | 2 / 3 | 84 / 63 | 7 | `NoSplitRead` witness, A retained |
| TraceReplace.cfg | 2 / 3 | 84 / 62 | 7 | `NoSplitRead` witness, B retained |
| TraceAccumulate.cfg | 2 / 3 | 84 / 61 | 7 | `NoSplitRead` witness, both retained |
| FailureWitness.cfg | 2 / 3 | 192 / 134 | 9 | `NoRecoveryAfterFailures` witness. Save fails, read fails, third check saves both matches |

All three ordinary `Accumulate` runs completed without invariant violations or deadlocks. The [manifest](manifest.json) checks the exact failures for the controls and witnesses. The trace cases omit the retention and release checks so all three policies reach the same comparison.

The model permits idle steps at the read limit. It assumes atomic saves and no fairness or eventual GitHub availability. It excludes changes of authority, lost create or add IDs, discards, unrelated drafts, warning text and [write dispatch](../ReviewDispatch/README.md). Changes to matching, serialization or persistence require revisiting the mapping.

In [GitHubDiscussionTests](../../Tests/MrReviewServiceCoreTests/GitHubDiscussionTests.swift), `gitHubRecheckRepairsThePersistedReceiptWithoutSendingAgain` reopens the journal and checks mutation count. `gitHubRecheckKeepsEarlierProofWhenTheOtherCommentNowMatches` reproduces the two reads, preserves a separate unsent draft and checks the warning about current edits.

Run the [shared recipe](../README.md#reproduce-from-the-repository-root) with `ReviewReceiptRecovery`. PlusCal 1.11 translated the isolated copy to `generated/ReviewReceiptRecovery.tla`. TLC 2.19 from TLA+ Tools 1.7.4 ran on Temurin 21.0.8+9 with one worker.
