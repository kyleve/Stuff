# 01a. Can a device safely retire old sync history?

**Status** `complete` · **Depends on** [01 · Versioned objects](01-replay.md) · [Overview](README.md) · [STU-391](https://linear.app/kve/issue/STU-391)

## Summary

A phone replacing shared history can lose a tablet’s correction if the tablet publishes while the phone is copying.

1. **Any device can prepare a checkpoint.** In the bounded model the service had to check the shared revision at publication. A check just before sending was too early.
2. **Cleanup needs proof of acceptance.** The model kept the old inputs until publication was confirmed and preserved uncertain uploads across interruption and retry.
3. **This check assumes the device can still catch up.** If the service has retired the device’s starting history, a later decision permits discarding even a recent unpublished save. This experiment cannot justify that loss or authorize deletion in a real store.

## Which refresh did we check?

A count or age threshold can trigger an attempt to replace shared history. Neither tells the phone whether its snapshot is still current. Even a backup taken when the phone started would miss the tablet’s later correction.

| Same unpublished correction on the phone | What happens to it | Evidence |
| --- | --- | --- |
| The phone is behind, but its edits are still eligible | Keep it queued through the refresh until covered by shared history. | Checked here |
| The service confirms the phone’s starting history has expired | [Forced resync](README.md#when-a-device-must-start-fresh) can discard it, even if recent. | Later decision to test in [03](03-transport.md#test-a-forced-resync) |

The owner requested bounded PlusCal reasoning on December 20. The [earlier model](../../Specifications/Where/CloudSyncKitCommitVisibility/README.md) tests one writer and partial receipt. It has no competing checkpoint publishers or deletion.

## Candidate to challenge

A checkpoint is a durable replacement for a specific set of older commits. A small publication record, called the head here, names the current checkpoint and newer commits. Test this proposed ordering in one authorized history.

For example, a traveler chooses [“Keep these dates”](02-local-contexts.md#when-the-traveler-keeps-the-displayed-dates). Saving only the dates loses which competing edits the traveler reviewed. The model represents the required outcome and that evidence separately. It need not reconstruct every superseded value.

1. Keep the published inputs. A candidate captures the head, stages a new checkpoint under a fresh identity and checks it against the head's independent description of the required data and evidence. Comparing against the device's own download could miss an omitted record. If anything is missing, defer publication.
2. Publish only if the head still matches the captured revision **at the write**. Every writer must participate. A competing write changes that revision. A rejected attempt must refresh before trying again.
3. Keep the inputs until publication is confirmed. Then retire only the exact inputs covered by that publication. If the reply is lost, recover from durable state. A changed head alone cannot show that a staged checkpoint is safe to delete.
4. A returning client can replace a stale baseline. Keep its pending work until the published history covers each stable edit identity. Recheck and retry a stale write against the refreshed state.

Consider a phone that publishes a checkpoint and crashes before seeing the reply. The tablet adds a new commit to that checkpoint. The phone now sees a different head, but the tablet still needs the checkpoint. A cleanup routine that deletes the phone's apparent failed upload can break a valid history. Check which checkpoint the current head actually references. Leave the upload intact whenever its status is uncertain.

A crash before the request reaches the server poses a second risk. The old head may still be current when the device restarts. Deleting the apparently unused checkpoint now would let the delayed request publish a broken reference. Test both orderings separately.

## What the race showed

![The tablet adds B after the phone submits a copy of A. Checking only at submission hides B. Checking again at publication rejects the stale copy and keeps both edits.](illustrations/compaction.svg)

This illustrates the [Preflight counterexample](../../Specifications/Where/CloudSyncKitCompaction/README.md#failure-traces-to-replay). A is the original history and B is a new tablet edit. Even a full check at submission is too early. Checking only whether the checkpoint ID changed also fails because the newer history can still use the same checkpoint.

## Decisions and revisions

December 20 · The [race above](#what-the-race-showed) supports competing proposals with a conditional write by every publisher. Only a confirmed winner may initiate cleanup of its covered inputs. Keep uncertain candidates intact. The model assumes the service can atomically compare and replace the head. How to prevent starvation or reclaim abandoned uploads remains open in [Q-06](README.md#q-06).

Keep the old recoverable data through verification and confirmed publication. The model assumes that durable storage preserves what it accepted. Before a destructive trial, independently test restoration and recovery of newer commits. No lifetime for a second backup follows from this result.

## Verification and limits

- Use the repository [protocol tooling](../../Specifications/Where/README.md) and [verification skill](../../.agents/skills/tla-verify-protocol/SKILL.md). Add a source-only PlusCal concern under `Specifications/Where/CloudSyncKitCompaction` with a manifest, configurations and mapping. No app, Swift test or live account changes.
- Start after a retention trigger with one durable published commit. Vary one and two compaction attempts and one and two independently pending uploads. Separate preparation from publication and cleanup. Include interruption or lost replies, delayed writes, retry and competing proposals. Treat a commit's data and necessary decision evidence as separate, finite obligations. Use an independent record of accepted commits to check recoverability.
- Challenge the same safety properties with premature deletion, partial replacement, stale publication, ambiguous cleanup and a refresh that drops pending work. Require a named violation and inspect each trace. Check each offline ID independently. It must remain in the durable queue or be covered in full by the current head. Use negated assertions to witness competition, successful resubmission after refresh, recovery and actual deletion. Check types and deadlock. Allow indefinite network delay without assuming eventual success.
- Run `./tla-check --list` and `./tla-check CloudSyncKitCompaction CloudSyncKitCommitVisibility`. Check the translated model and logs, then `git diff --check` and plan references. Retain the source, cases, bounds, tools, results and proposed regression schedules. Keep generated files under ignored build storage.
- Exhaust the finite candidate or reject it with a trace. Treat a timeout, unreachable premise or unjustified assumption as inconclusive and record the next comparison. Limit this pass to checkpoint handoff. The check cannot establish how to compress semantic evidence, CloudKit feasibility, protection against corruption, storage limits or progress under continuous writes. No permission to purge follows from this experiment.

## Progress and resume point

December 20 · design source `96b6f0652` and the owner's compaction discussion. [Independent review](README.md#plan-review) complete. Read #754 at 22:19 UTC with no comments, reviews or threads. The owner requested this model. Ran it under revision `da1ed199-aaef-4a86-9065-d55db10edca3` on [#754](https://github.com/kyleve/Stuff/pull/754). [Q-06](README.md#q-06) owns the design decision. The [model and counterexamples](https://github.com/kyleve/Stuff/commit/f591d121edc2d77b3e5b3ca16c18ab027c8d2a24) are published in that PR. [03](03-transport.md#check-checkpoint-publication) owns the adapter replay. [Q-04](README.md#q-04) still governs fresh baselines and evidence removal.

[US-01–03 · R-02–05, R-08](README.md#requirements) · [X-01–04](README.md#exclusions)

December 20 · [18 compaction cases](../../Specifications/Where/CloudSyncKitCompaction/README.md#cases-and-results) and nine earlier visibility cases matched the expected outcomes. The candidate exhausted 123 and 94,769 distinct states. Ten weaker designs failed and six schedules were witnessed. The initial run exposed a guard reading the refreshed revision too late. Corrected it and the recovery witness with parallel assignments, checked the generated translation and reran. [Next checks](03-transport.md#check-checkpoint-publication) remain proposed. No Swift, device, storage or CloudKit test ran.
