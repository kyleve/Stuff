# Find and replay Where sync failures in unit tests

Imagine two phones are offline. Phone A records a GPS visit on Friday. On B, you log Saturday manually. Each phone should show its own edit immediately. Once the edits arrive, both reports should include Friday and Saturday. If both reports lose Friday, a test that checks only whether the phones agree would pass.

The proposed [sync fuzzer](https://linear.app/kve/issue/STU-355) runs the same edits with different delivery orders in two isolated stores. It tracks what each phone should see from the actions the test requested and the deliveries that succeeded. A **trace** is the ordered list of those actions and deliveries. A **seed** is a number that lets the generator choose the same order again. Saving the trace itself lets us replay a failure even after the generator changes.

The [two-phone rollout](../2026-11-29-where-sync-rollout/README.md) can proceed independently. Its signed trial checks what iCloud actually delivers. These unit tests let us reproduce a particular order of events without waiting for iCloud.

## Design and execution order

```mermaid
sequenceDiagram
    participant A as Phone A test store
    participant Q as Test delivery queue
    participant B as Phone B test store
    A->>Q: Commit GPS sample S
    B->>Q: Commit manual entry M for another day
    Note over A,B: A sees S and B sees M
    Q->>B: Save row S then wake observers
    Q->>A: Save row M then wake observers
    Note over A,B: Both edits must contribute to the final reports
```

Each test phone uses Where’s real writers, store and report code. The test controls the gap between a local commit and the arrival of rows in the other store. SwiftData delegates that part to the system on devices. The separate compatibility protocol already has test controls for its server and the receipt each phone saves after verification. [SwiftData sync](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices) · [Where testing guidance](../../Where/Guidance/testing.md) · [Compatibility model](../../Where/Specifications/CompatibilityPublication/README.md)

1. [Replay edits between two stores](01-two-store-replay.md) is ready. Start with one GPS visit, then exercise offline edits and repeated deliveries. Keep independently created rows distinct even if both describe Friday. The existing simulated import merges entries by day and could hide a collision.
2. [Exercise failures and keep regressions](02-faults-and-regressions.md) is an outline. Use the first working trace and its measured runtime to decide how many more schedules fit in ordinary unit tests. Shorten a failing trace by hand into a named test first. Consider automatic reduction if that proves costly.

### What if the two phones disagree about Friday?

If both edit the same note or the same trip field offline, the later original UTC edit wins. Deliver the earlier edit last to make sure the result survives. When an archive and the phone explicitly disagree about a manual day, Backup Merge should keep the phone’s choice and flag the conflict in the summary.

A harder case is when each phone supplies a complete, incompatible account of where the user spent Friday. The store sorts manual rows by day alone. As the report processes each authoritative row, it replaces the day's regions. Two arrival orders could therefore produce different reports from the same saved rows. This is a hypothesis from reading the code. Run both orders and flag disagreement even while the intended winner remains open. [Manual-day reads](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Aggregation](../../Where/WhereCore/Sources/Days/DayAggregator.swift)

## User stories and requirements

| Story | Requirement | Where to verify it |
| --- | --- | --- |
| US-02 · Find sync failures in unit tests | R-02 · Run real writes in two isolated stores and schedule imports separately. | [01](01-two-store-replay.md) |
| US-02 | R-03 · Check expected contents on each phone during disconnection and after delivery. | [01](01-two-store-replay.md) |
| US-02 | R-04 · Prove each rare failure occurred, check safety during interruption and verify recovery when delivery can finish. | [02](02-faults-and-regressions.md) |
| US-03 · Keep a test for each defect | R-05 · Replay concrete actions independently of the generator. Shorten the failing case and prove it passes after the fix. | [01 · Trace](01-two-store-replay.md), [02 · Regression](02-faults-and-regressions.md) |
| US-03 | R-06 · Run a small fixed suite by default and allow larger repeatable runs on demand. | [02](02-faults-and-regressions.md) |

**Scope**

- X-01 limits this work to unit tests. Installing builds, changing Development defaults, deploying a schema and fixing individual product issues require separate work.
- X-02 limits the simulation to changes Where can observe in the store. Keep test controls in test sources and exercise notification classification in the existing local history tests.
- X-03 requires synthetic data throughout fixtures and failure output. Keep personal archives, account identifiers and location traces out of the test suite.

## Questions and decisions

The [rollout assessment](../2026-11-29-where-sync-rollout/README.md#scope-and-decisions) keeps the original US-01, R-01 and decisions Q-01 and Q-02 about the first installation. The fuzzer keeps its existing requirement and decision numbers.

- **Q-03 · Deferred.** If the whole-day example above diverges, keep the trace, file the finding and ask how to select and audit the winner. Both phases can detect disagreement now. A confirmed failure blocks the dependent step until the required regression passes with the agreed policy. [Phase 02](02-faults-and-regressions.md)
- **Q-04 · Closed.** On December 2 the owner chose the later original UTC edit for conflicting notes and individual stay fields. Keep the winning author and preserve compatible edits to different fields. Both phones must resolve exact ties identically. Using the existing revision-ID convention is a proposal. [Shared-edit decisions](https://github.com/kyleve/Stuff/pull/627)

## Plan review and handoff

The November 29 review added creation, editing and deletion of the same row, and a check immediately after backup Replace that device removal survives.

On December 2 we reviewed the landed authorship fields and both phases against the revised planning guidance. Existing tests can cover a single writer, notification or compatibility failure. Two stores are necessary when the result depends on the order of commits on different phones. Use a short list of Swift actions and vary the delivery order. Check both the original author IDs in the backup and the values that Where shows users. In response to the owner’s December 2 readability review, the revised phases follow one edit through both stores and group failure cases by the question each answers. [Reviewed main revision `f6c144165`](https://github.com/kyleve/Stuff/commit/f6c1441650230ff19984891828453a328d26af58) · [Planning guidance](https://github.com/kyleve/Stuff/pull/635)

## Planning checkpoint

On December 12, 2026 the owner chose to review and land the rollout first. We checked both phases against the [original proposal](https://github.com/kyleve/Stuff/tree/5cf667bbb55d8fee882d4d88438c3d5564198198/Plans/2026-11-29-where-sync-fuzzer). Phase 01 still starts with a single sample. The [phase 02 coverage](02-faults-and-regressions.md#test-ownership) now checks that a joining phone skips saved choices and leaves the list untouched. Editing the list is a separate Settings case. The [device trial](../2026-11-29-where-sync-rollout/01-two-phone-trial.md) can supply examples, but neither phase needs a signed device or a personal archive.

Implementation awaits a separate request. Begin [phase 01](01-two-store-replay.md#resume-point-and-outcome) with one A-to-B sample. Use its replay and simulator timing to [refine phase 02](02-faults-and-regressions.md#recovery-decisions-and-execution). Runtime and defects remain to be measured.
