# 01b. Does compacting history change the next edit?

**Status** `ready` · **Depends on** [01 · Versioned objects](01-replay.md) and [01a · Compaction](01a-compaction.md) · [Overview](README.md) · [STU-391](https://linear.app/kve/issue/STU-391)

Two phones both show March 1–8. One still has the entire history. The other has only a checkpoint. Now a third device extends the stay to March 12. If the first phone remembers a competing March 9 arrival and the checkpoint forgot it, the phones can show different trips for the first time **after** the extension.

The owner requested this PlusCal comparison on December 21. [01a](01a-compaction.md#verification-and-limits) checks publication with a known set of required facts. This experiment asks [Q-06](README.md#q-06) which facts a proposed summary must carry forward to preserve behavior.

## Compare the same future

Give both readers the same compatible baseline and the same complete authored edits, including original identities and the alternatives each editor knew. Compact only the second reader, at any point and repeatedly. Compare after every delivery, retry and checkpoint. A fresh reader of the checkpoint has no access to the reference history.

The phone's March 9 arrival (A) conflicts with the tablet's March 8 departure. Both edits were valid when made. The automatic fallback shows **March 1–8** and hides A. On the tablet, saving a departure of March 12 now accepts March 1. A different writer who saw only the original March 1–10 can make the same extension without settling A.

Compare these illustrative continuations when that different writer extends the stay.

| Action before the independent extension | Required on both readers after it |
| --- | --- |
| Only an automatic fallback | **9–12**, with A as the arrival |
| Save 1–7 from the fallback, then lose departure to the extension | **1–12**, with the original arrival. The earlier date save settled A. |
| Explicitly keep March 1 over A | **1–12**, with the original arrival and the same resolution decision |

Also deliver [the same March 9 edit](03-transport.md#two-deliveries-of-march-9) as a retry and as an unseen edit. Compare provenance when two authors chose the same date. Test a phone replacing its arrival after clock rollback and a tombstone racing an offline edit. A new stay under a different ID survives.

## Bounded comparison

1. Add a source-only PlusCal concern in `Where/Specifications/CloudSyncKitEquivalence` using the [repository checker](../../Where/Specifications/README.md) and [verification guidance](../../.agents/skills/tla-verify-protocol/SKILL.md). Start from the [date rules](02-local-contexts.md#when-a-hidden-arrival-can-return) at [ed711dc5c](https://github.com/kyleve/Stuff/tree/ed711dc5c14c1734c6d249300f9c0a8da360083e).
2. Compare an immutable collection of all delivered edits with a checkpoint plus newer inputs. Try retaining eligible field candidates, their validated pairs, scoped evidence of supersession and decisions, and the deletion identity. Allow delivery in any order and duplicate inputs. Use one original stay, at most one replacement and a finite set of authored edits. Vary the set and which arrival the tablet saw. Treat installation and each complete input as atomic. Publication races remain with 01a.
3. Check equality of visible dates, field revisions, authors, times and validation companions, automatic fallback, accepted conflict scope, explicit choice and deletion behavior. Compare the original decision's identity, author, time and selected revisions separately from the selected fields. Before supplying a local date save, have each reader recover the inputs for its own preview, including the exact alternatives it would settle. Sharing a precomputed decision could hide a missing arrival.
4. Check types and deadlock. Require witnesses for actual removal followed by more input, both March 9 outcomes and a late edit after deletion. Include independent expected outcomes so a shared selection mistake cannot pass just because both readers agree.
5. Challenge the same invariants with weaker summaries. Lose a hidden value, forget a decision, conflate equal dates, change authorship, or discard a tombstone. Inspect every failing trace and carry the distinguishing schedules into [03](03-transport.md#two-deliveries-of-march-9). Keep a real failure of the candidate as evidence against it.

## Acceptance and recovery

Run `./tla-check --list` and `./tla-check CloudSyncKitEquivalence` from the repository root. Inspect the translation and logs in the isolated run directory. Record bounds, cases, counts, tools, assumptions and counterexamples beside the model. Verify links, plan dependencies and `git diff --check`. Keep generated files out of Git.

Limit this pass to two finite input sizes and targeted controls. An exhausted candidate with reachable premises and expected failures supports only these cases. A valid counterexample can complete the experiment by rejecting a design. An interruption, unreachable premise or incomplete search leaves the result inconclusive. Record the gap, correct any mapping error and rerun before relying on it.

This checks the proposed merge behavior for complete inputs. It cannot establish a storage bound, arbitrary policy behavior, safety of partial delivery, expiry or any production implementation. No Swift changes, data removal, live trial or authorization to compact follows.

## Progress and resume point

December 21 · the owner requested this comparison at design source `ed711dc5c`. Checked [#754](https://github.com/kyleve/Stuff/pull/754) at 15:17 UTC with no review feedback. The owner authorized the bounded verification only. [Review](README.md#plan-review) complete. Next run the comparison under revision `c128a8e9-ac8f-4584-814a-5a8ce288d1ff`. [Q-06](README.md#q-06) remains open for storage and linked delivery.

[US-01–03 · R-02–05, R-08](README.md#requirements) · [X-01–04](README.md#exclusions)
