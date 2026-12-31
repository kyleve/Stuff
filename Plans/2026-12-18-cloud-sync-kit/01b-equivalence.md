# 01b. Does compacting history change the next edit?

**Status** `complete` · **Depends on** [01 · Versioned objects](01-replay.md) and [01a · Compaction](01a-compaction.md) · [Overview](README.md) · [STU-391](https://linear.app/kve/issue/STU-391)

## Summary

Two phones showing March 1–8 can disagree after the next edit if one replaced its history with a checkpoint that forgot which dates the traveler accepted.

1. **An automatic fallback leaves alternatives open.** A March 9 arrival can become valid again when a writer who never saw it extends departure to March 12.
2. **A deliberate choice survives the save that recorded it.** Accepting March 1 can still settle the known March 9 edit after a later departure wins. A different edit with the same date can still compete.
3. **The bounded readers agreed on more than dates.** They also agreed on authorship, revisions and decisions. [Eight weaker summaries failed](#what-the-comparison-showed). The experiment leaves the minimum safe checkpoint size open.

The owner requested this PlusCal comparison on December 21. [01a](01a-compaction.md#verification-and-limits) checks publication given a set of required facts. This experiment asks [Q-06](README.md#q-06) which facts preserve behavior.

## Compare the same future

Give both readers the same compatible baseline and the same complete authored edits, including original identities and the alternatives each editor knew. Compact only the second reader, at any point and repeatedly. Compare after every delivery, retry and checkpoint. A fresh reader of the checkpoint has no access to the reference history.

The phone’s March 9 arrival (A) conflicts with the tablet’s March 8 departure. Each edit was valid when made. The automatic fallback shows **March 1–8** and hides A. The tablet has received both edits. Saving a change to either date from that preview accepts the displayed range for the conflicts the editor knows about. Simply seeing the fallback settles nothing.

Compare two illustrative saves of departure on March 12. The result depends on what the saving editor knew. The full and compacted readers must agree within each row.

| Preview before editing | Did the editor know A? | After the March 12 save |
| --- | --- | --- |
| Original March 1–10 on a third device | No | **9–12**. A can now fit. |
| March 1–8 fallback on the tablet | Yes | **1–12**. The date change accepts March 1 over A. |

Now keep the third device’s independent extension fixed. Vary only what happened on the tablet before the extension won.

| Tablet action | Required on both readers after the extension |
| --- | --- |
| Leave the fallback alone | **9–12**, with A as the arrival |
| Save 1–7 from the fallback | **1–12**, with the original arrival. The losing date save still settled A. |
| Explicitly keep March 1 over A | **1–12**, with the original arrival and the same explicit decision |

Now let two authors choose March 9. In the first run the tablet saw the phone’s arrival A before extending the fallback to March 12. In the second it saw only the Mac’s arrival B. [Deliver A to both](03-transport.md#two-deliveries-of-march-9). A is a retry for the first, which stays at **1–12**, and new for the second, which becomes **9–12**. Compare the author and revision as well as the date.

Also test a phone replacing its arrival after clock rollback and a tombstone racing an offline edit. A new stay under a different ID survives.

## Bounded comparison

1. Add a source-only PlusCal concern in `Specifications/Where/CloudSyncKitEquivalence` using the [repository checker](../../Specifications/Where/README.md) and [verification guidance](../../.agents/skills/tla-verify-protocol/SKILL.md). Start from the [date rules](02-local-contexts.md#when-a-hidden-arrival-can-return) at [ed711dc5c](https://github.com/kyleve/Stuff/tree/ed711dc5c14c1734c6d249300f9c0a8da360083e).
2. Compare an immutable collection of all delivered edits with a checkpoint plus newer inputs. Try retaining eligible field candidates, their validated pairs, scoped evidence of supersession and decisions, and the deletion identity. Allow delivery in any order and duplicate inputs. Use one original stay, at most one replacement and a finite set of authored edits. Vary the set and which arrival the tablet saw. Treat installation and each complete input as atomic. Publication races remain with 01a.
3. Check equality of visible dates, field revisions, authors, times and validation companions, automatic fallback, accepted conflict scope, explicit choice and deletion behavior. Compare the original decision's identity, author, time and selected revisions separately from the selected fields. Before supplying a local date save, have each reader recover the inputs for its own preview, including the exact alternatives it would settle. Sharing a precomputed decision could hide a missing arrival.
4. Check types and deadlock. Require witnesses for actual removal followed by more input, both March 9 outcomes and a late edit after deletion. Include independent expected outcomes so a shared selection mistake cannot pass just because both readers agree.
5. Challenge the same invariants with weaker summaries. Lose a hidden value, forget a decision, conflate equal dates, change authorship, or discard a tombstone. Inspect every failing trace and carry the distinguishing schedules into [03](03-transport.md#two-deliveries-of-march-9). Keep a real failure of the candidate as evidence against it.

## Acceptance and recovery

Run `./tla-check --list` and `./tla-check CloudSyncKitEquivalence` from the repository root. Inspect the translation and logs in the isolated run directory. Record bounds, cases, counts, tools, assumptions and counterexamples beside the model. Verify links, plan dependencies and `git diff --check`. Keep generated files out of Git.

Limit this pass to two finite input sizes and targeted controls. An exhausted candidate with reachable premises and expected failures supports only these cases. A valid counterexample can complete the experiment by rejecting a design. An interruption, unreachable premise or incomplete search leaves the result inconclusive. Record the gap, correct any mapping error and rerun before relying on it.

This checks the proposed merge behavior for complete inputs. It cannot establish a storage bound, arbitrary policy behavior, safety of partial delivery, expiry or any production implementation. No Swift changes, data removal, live trial or authorization to compact follows.

## What the comparison showed

**A decision can outlive the edit that recorded it.** The tablet accepted March 1 when saving March 1–7. The independent March 12 departure won later. The checkpoint still needed the tablet's decision to reject a late copy of A. Both readers showed March 1–12 with the original arrival, the independent departure and the tablet's own decision.

The [candidate and eight counterexamples](../../Specifications/Where/CloudSyncKitEquivalence/README.md#traces-and-results) distinguish automatic fallback, acceptance and explicit choice. A summary that kept just one of two hidden March 9 arrivals preserved the display, authors and fallback but changed what the next Save would settle. Another that rejected March 9 by value failed only when the other writer's edit arrived.

The candidate retained eligible alternatives, original validated pairs, decisions and the IDs they cover separately from the current winners. It also kept the deletion identity. This was sufficient for these inputs. They cannot tell us the smallest safe representation or how to retire a nested commit.

## Decisions and revisions

December 21 · Preserve the decision independently of the winning value, as the [losing departure](#what-the-comparison-showed) requires. The later [whole-tree rule](README.md#when-can-a-commit-tree-retire) goes beyond this one-stay experiment.

## Progress and resume point

December 21 · the owner requested the comparison at `ed711dc5c`. Checked [#754](https://github.com/kyleve/Stuff/pull/754) at 15:17 UTC with no review feedback. Executed [the reviewed plan](https://github.com/kyleve/Stuff/tree/9a30bc979012733dd566bbf687569be686d95af9/Plans/2026-12-18-cloud-sync-kit) under revision `c128a8e9-ac8f-4584-814a-5a8ce288d1ff`. `./tla-check --list` discovered the concern. `./tla-check CloudSyncKitEquivalence` matched all 17 expectations. The small and full searches exhausted 216 and 634,960 distinct states without error or deadlock. Inspected the translation, eight counterexamples and seven reachability traces.

Published [the model and evidence](https://github.com/kyleve/Stuff/blob/33d1b5c96eb1ef6e5b5ba820380f321f4f25e182/Where/Specifications/CloudSyncKitEquivalence/README.md#traces-and-results) at `33d1b5c96` on [#754](https://github.com/kyleve/Stuff/pull/754). Independent review matched the checked source, configurations, results and traces to the report. Verified local links, phase dependencies and `git diff --check`. The bounded experiment is complete.

[02](02-local-contexts.md#what-must-hold-across-retries) and [03](03-transport.md#two-deliveries-of-march-9) carry these traces into future checks. [Q-06](README.md#q-06) still needs to establish that a replacement preserves the effects of a complete nested tree. No storage or live work requested.

[US-01–03 · R-02–05, R-08](README.md#requirements) · [X-01–04](README.md#exclusions)
