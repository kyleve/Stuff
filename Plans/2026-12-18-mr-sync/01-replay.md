# 01. Can two devices keep both edits?

**Status** `ready` · **Depends on** None · [Mr Sync for Where](README.md) · [STU-391](https://linear.app/kve/issue/STU-391)

A phone changes France to Spain while a disconnected tablet extends the same stay from March 10 to March 12. If both devices later display France through March 12, they agree and still lost an edit. This experiment asks whether immutable changes grouped into commits preserve the intended result after partial delivery, retries and restart.

## What would rule it out?

Compare one control and one candidate using identical edits. Use the [current whole-stay winner](../../Where/WhereCore/Sources/Forecasting/PlannedStayRecord.swift) as a control. Give the tablet the later timestamp. The control should lose Spain. A candidate must retain Spain and March 12 with the correct authors, even when it receives the tablet's commit first. Inspect the original phone and tablet IDs on the region and departure respectively.

One counterexample rules out a candidate for that guarantee. An inconclusive result can finish the experiment if the trace, bounds, missing evidence and next decision are recorded. It cannot justify adoption. This is a proposed test of local semantics with synthetic data. No deployed database or CloudKit behavior is inferred.

## Experiment design

The phone and tablet each start with their own copy of the same stay. The third installation starts empty and receives the initial commit too. Compare all three after delivery and after rebuilding. Limit each case to two linked stays or one region, fixed typed IDs and times, and simulated v6 and v7 readers. Run both delivery orders for each pair and the six orders for the three-edit case below. Repeat each delivery once and interrupt at each named boundary. Keep one small fixture per case. Reuse the [two-store replay proposal](https://github.com/kyleve/Stuff/pull/626) if available. It is a separate plan under [STU-355](https://linear.app/kve/issue/STU-355).

### 1. Capture what each editor saw

In a proposed `Where/WhereCore/Tests/MrSyncReplayTests.swift`, build the control from real [PlannedStay](../../Where/WhereCore/Sources/Forecasting/PlannedStay.swift) values. Use [PlannedStayEdit](../../Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift) for the linked preview. Reuse [exact-date fixtures](../../Where/WhereCore/Tests/PlannedStayTestSupport.swift) with fixed stay IDs. Give the two writers distinct authors when constructing revisions. Keep the candidate private to tests. Use [Where's testing rules](../../Where/Guidance/testing.md) and [Swift conventions](../../.agents/references/swift-conventions.md). Set expected values independently of the resolver.

Capture the original value and revision when the edit starts. Compare each submitted field against that baseline. Changing a date and then restoring it emits nothing for the date. Distinguish omission from an explicit clear. Refresh an untouched field and its baseline together. Preserve the baseline of an edited field until the edit resolves.

### 2. Exchange changes without shared memory

Try one immutable commit containing an ID, author, account and generation binding, observed predecessor IDs, declared members and required dependencies. Give each change a stable field ID, target identity, operation, original edit time and minimum reader requirement bound to its payload. Represent deletion as a change naming the object being removed. The wire format remains open.

Deliver copies through a scripted queue, including a member arriving before its description. Keep incomplete work separate. Verify membership and dependencies, then apply the whole compatible commit to a local view. Record the processed ID with the effect. The same ID with different contents is a conflict. For the scalar field experiment, a later edit to a field supersedes the edits to that field it observed even when clocks disagree. Compare concurrent edits using the declared field policy.

### 3. Challenge the result

| Injected schedule | Required observation |
| --- | --- |
| Change then undo every field. Save twice. | No durable change, timestamp advance, upload or observer update. |
| Lose the acknowledgement, edit again, then retry the first save. | The later correction survives. One effect for the first ID on each reader. |
| Edit the same stay's destination offline at different UTC instants. Deliver the earlier one last. Repeat with equal instants. | For different times, the later original edit and its author win. For a tie, retain both inputs for [Q-02](README.md#q-02). |
| Move the exact boundary between two stays from March 10 to March 12. Deliver just one member and restart. | Every published pair is 10/10 or 12/12. After valid completion, all readers see 12/12. |
| Add an opaque optional badge to a synthetic New York region. A reader unaware of badges changes only its color. Rebuild. | A capable reader still sees the unfamiliar value. A change requiring a newer reader blocks unsafe use before filtering or decoding. |
| Race a v6 delete with a v7 edit. Replay a deletion after recreation with a new identity. | Preserve incompatible evidence intact and never erase the replacement. Reproduce the [last-check race](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift#L126-L164) separately against real storage in 02. |
| Combine individually valid dates into a reversed stay, or edit a deleted stay concurrently. | Never publish an invalid stay. Record both inputs and stop short of choosing the user-visible conflict outcome under [Q-02](README.md#q-02). |

### When a newer edit has an earlier timestamp

A pairwise comparison can produce different winners depending on delivery order. In this illustrative schedule the phone's clock moves backward. All three original edit times are UTC on the same day.

| Edit | Destination | Observed before editing |
| --- | --- | --- |
| A · phone at 16:10 | Spain | Original stay |
| B · tablet at 16:05 | Portugal | Original stay |
| C · phone at 16:00 | Italy | A |

C deliberately replaces A. A would beat B by time, B would beat C by time, and C supersedes A by observation. Test a candidate that first removes superseded edits from consideration, retaining their history, then compares concurrent B and C. It should select Portugal and B's author in all six orders, including when C arrives before A. Compare with folding pairs as they arrive. Record a disagreement for [Q-02](README.md#q-02) before adopting a rule.

### 4. Check the visibility guarantee

Can a restart, duplicate or late completion expose half a linked move? Existing [store serialization](../../Where/Specifications/StorePerformSerialization/README.md) covers one owner. It does not establish this property for independently delivered members.

Propose a bounded PlusCal model in `Where/Specifications/MrSyncCommitVisibility/` under the [verification skill](../../.agents/skills/tla-verify-protocol/SKILL.md). Separate receiving, staging, verifying membership, durable application, acknowledging, notifying and restarting. Map each atomic step to the candidate. Record the assumption if publication and the processed ID need one durable transaction.

Check one and two commits of two members with one interrupted apply and one retry. Require complete visible pairs, at most one effect per ID and no uncommitted publication. Every acknowledged ID must have durable evidence of its effect recoverable after restart, even if a later edit has superseded its visible value. Witness partial receipt, restart and successful application. Publishing each member immediately must fail the pair invariant. Acknowledging before durable application must show a missing effect after restart. Retain deterministic Swift reproductions. Make no assumption about eventual network delivery.

## Acceptance and recovery

Run from the repository root when executing this experiment.

| Requirement | Procedure and evidence |
| --- | --- |
| [US-01, R-02](README.md#requirements) | `./test --only WhereCoreTests/MrSyncReplayTests` with the proposed suite. Show the control loss and candidate results after each step, including authors and raw IDs on a fresh reader. |
| [US-02, R-03](README.md#requirements) | `./tla-check --list` then `./tla-check MrSyncCommitVisibility StorePerformSerialization`. Record controls, witnesses, bounds, exact results and any unverified atomicity requirements. |
| [US-03, R-04](README.md#requirements) | Inspect retained unknown bytes, deletion targets and minima in the same Swift runs. Replay after recreating the view from the received history. |
| [X-01–04](README.md#exclusions) | Inspect the diff for test and specification isolation. No production paths, live sync, cleanup of remote history or commitment to a backend. |

Start each independent run from the fixture. Within a run, simulate restart by discarding volatile state and rebuilding only from that reader's surviving durable records. Retry unacknowledged work from the sender's retained state. Never restore a missing effect from the expected answer or another reader's memory. Phase 02 separately exercises real file durability.

Keep minimized schedules, expected outcomes, model inputs and the decision in Git. Remove temporary databases after closing observers. If a control fails to expose its intended problem, repair the fixture before interpreting a passing candidate.

## Progress and resume point

December 18 · proposed from the owner's offline editing discussion. No implementation or results yet. Ready for the local experiment only. On authorization, check current [#626](https://github.com/kyleve/Stuff/pull/626) and [#738](https://github.com/kyleve/Stuff/pull/738) evidence, then start at step 1. Record any rejected assumptions here and revise [02](02-local-contexts.md) and [03](03-transport.md) before selecting a design.
