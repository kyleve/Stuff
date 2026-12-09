# 01. Replay edits between two Where stores

**Status** `ready` · **Dependencies** None · [Series overview](README.md)

## Deliverable

Start with one Friday GPS visit. Phone A records it while B is offline. A should immediately show the visit. After delivery, B should show the visit and identify A as the recorder. If B drops the visit, the failure should tell us which step first produced the wrong value and give us the exact Swift actions to run again.

Each “phone” is a separate Where store inside `WhereCoreTests`. This phase builds the smallest test that can replay the example, then uses the same operations to vary delivery order. A developer can paste a failing sequence into a named test and rerun it from two empty stores.

## Why keep two stores?

Where already has a helper called `simulateRemoteDayImport`. It finds or creates a row for a day in the receiving store’s current generation. That works when the question is whether the app refreshes after a change.

Now suppose both phones create a Friday entry while offline. Those are two independent rows. Merging them by date inside the test would hide any bug in how Where reads the pair. A second delivery of the very same row is different again. Where should see that row only once.

Use two real stores and let the test save the incoming rows directly through a separate SwiftData context. Existing tests already make external saves this way. Preserve the source generation, which tells Where whether the row still belongs to the active history after a reset. [Store factory](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Scripted remote changes](../../Where/WhereCore/Sources/Persistence/StoreRemoteChangeSource.swift) · [Store tests](../../Where/WhereCore/Tests/SwiftDataStoreTests.swift)

## Data flow

The trace is a Swift list of actions to perform in order. For each action the test runs Where’s code and independently predicts what each phone should see. This catches data loss even if both reports eventually agree on the same wrong result.

```mermaid
flowchart LR
    T["Explicit trace"] --> W["Phone A or B · local write"]
    W -->|Committed row values| Q["Pending deliveries"]
    Q -->|Scheduled batch| I["Other phone · external context save"]
    I -->|Separate scheduled wake| N["Scripted remote-change source"]
    T -->|Expected effect of each command| E["Independent expectations for A and B"]
    I --> R["Read both phones through Where"]
    W --> R
    R --> C["Compare at each checkpoint"]
    E --> C
```

Only the test needs to hold back a delivery or decide when to notify the receiving app. Keep that state beside the action list in the existing test bundle. An ordinary Swift literal works for hand-written cases and generated failures alike. Extract helpers as schedules begin to share actions. [WhereCore test contract](../../Where/WhereCore/Tests/AGENTS.md) · [Testing guidance](../../Where/Guidance/testing.md)

## Steps

### 1. Record and deliver Friday’s visit

Give each phone its own `SwiftDataStore.makeContainer(storage: .inMemory)`. Wrap it with `inMemory(modelContainer:remoteChangeSource:)` so the test can signal when the app learns about incoming changes. Give each `WhereServices.forTesting` a distinct `InstallationRecordingContext` and installation ID. Fix the clock and calendar and use synthetic inputs.

Record the visit through `DayJournal.ingest`. For the manual entries below, use `addManualDay`. These production writers stamp the installation that made the change. The persistence observer also identifies the local store instance that wrote a transaction. That identifier serves a different purpose. B can write an incoming transaction locally while A remains the recorder. [DayJournal](../../Where/WhereCore/Sources/Journal/DayJournal.swift) · [Test setup](../../Where/WhereCore/Tests/DayJournalTests.swift)

Deliver the visit in three separately observable steps.

1. After A’s commit succeeds, read the stored values and queue the delivery. A failed write adds nothing to the queue. Verify B still has no visit before delivery.
2. When the trace allows delivery, save the row in a fresh external `ModelContext` on B. Copy the generation, payload and author. Mark the delivery complete only after B saves. Confirm B can already read the row.
3. Signal B’s remote-change observer. Wait until B’s report reflects the visit and its region. Several commits can share a single notification, so check the final contents even when the number of notifications varies.

At each checkpoint, compare `readSnapshot` and the production report with the effects the trace requested and the deliveries that actually succeeded. Derive expected membership, values and authors independently of the rows Where returned. Include the raw identifiers used by archives, corrections and readers. A visit must retain A’s `recordingDeviceID`. A manual entry must retain its `changedByDeviceID` even if it has no note or audit entry.

### 2. Distinguish a new row from a retry

A sample already has a UUID. For manual rows, assign a short test name when the trace needs to target the same row for an update, deletion or retry. The two independent Friday entries get different names. Preserve the order of successive versions of one row. If an older delivery repeats after a newer update, keep the newer version.

Exercise these cases with explicit action lists before varying the order automatically.

- **Independent days.** Disconnect the phones. A records Friday and B adds Saturday. Deliver in both orders and repeat a batch. Each report should contain both days.
- **Two additions on Friday.** Give each phone a different additive entry for the same day. After delivery both contributions should survive. The question of which conflicting whole-day replacement should win is tracked separately in Q-03.
- **Edit and remove one entry.** Use a day with no GPS samples so the result depends only on the manual entry. A creates the entry and B receives it. A changes its region and note. Deliver that update twice and check B’s new values. A removes the entry. Deliver the deletion twice and check that B no longer shows it. Logged Days has separate product tests for retaining GPS corrections.
- **Rollback and retry.** Stage two values in one `perform` and throw before saving. Check both stores for any effect of the failed operation. Retry and verify one successful commit.

### 3. Vary the order and keep each failure replayable

Use the seeded generator from the flight tests to choose legal orders for independent rows and batches. A seed lets us repeat a run while the generator stays the same. To reproduce a bug months later, print the actual action list as a Swift literal. Include the synthetic identities, clock values and delivery order. If a generated ID affects which change wins, preserve the committed fields needed to recreate that choice. [FlightTrajectoryGenerator](../../Where/WhereCore/Tests/FlightTrajectoryGenerator.swift)

Alongside the trace, report the seed, the first failing step, the expectation that failed and the observed value. For example, a missing Friday visit should identify the phone and sample that disappeared. [Phase 02](02-faults-and-regressions.md) describes how to shorten the sequence and keep it as a permanent regression test.

## Acceptance and verification

These checks cover US-02 (detect two-device failures) and US-03 (keep them reproducible). Run commands from the repository root during implementation. [Requirements and exclusions](README.md#user-stories-and-requirements)

1. **Run the ordinary cases (R-02, R-03).** Run `./test --only WhereCoreTests/SyncFuzzerTests --only WhereCoreTests/StoreRemoteChangeSourceTests`. Record where each required transition actually occurred. In particular B must be able to read an incoming batch before its notification. Keep the existing tests for writes from another store instance passing.
2. **Demonstrate that the checks catch loss (R-03).** Temporarily drop an expected incoming sample in the test adapter. In a separate run, collapse two independent same-day rows into one. The focused suite should name the missing sample or lost contribution at the first affected step. Restore the adapter and confirm the suite passes.
3. **Reproduce the failure (R-05).** Paste one emitted trace into a named test. Run it twice from fresh stores and compare the values at each step. With the dropped-sample fault active, change which seed the generator would choose. The literal must still fail at the same step. Remove the fault and commit the passing example.
4. **Check the default run and scope (R-02, X-01 through X-03).** Run `./test WhereCoreTests` and `./swiftformat --lint`. Record the default seed count, maximum trace length and focused simulator runtime. Verify the ordinary bundle runs the bounded cases. Keep the interpreter, synthetic data and delivery controls in test sources. Live accounts, signed builds and changes to production replication are outside this phase.

## Recovery

Save the trace before changing the generator. Replay from fresh stores and inspect the first discrepancy. Could that order actually occur? Did the test predict the right state? If both answers are yes, keep the reproducer with the Where defect in Linear and use it for the fix’s regression test. Resolve any policy or scope change in the overview before adjusting the expectation.

## Decisions and revisions

November 29, 2026. The unit-test request calls for independent stores and repeatable inputs. The existing LifecycleKit fuzzer demonstrates how to use fixed seeds and independent expectations. [LifecycleKit example](../../Shared/LifecycleKit/Tests/LifecycleRunnerFuzzTests.swift)

December 2. The review incorporated the merged authorship fields. Starting with a literal list of actions lets the first case work without a trace decoder or a general transport model for every record type.

## Progress and execution record

- [ ] Follow one visit through both real stores and check the result independently.
- [ ] Exercise the common cases, vary delivery order and prove the suite detects both deliberate faults.
- [ ] Verify literal replay and ordinary bundle execution. Review and publish the implementation with simulator timings.

## Resume point and outcome

Implementation awaits authorization. Begin with the A-to-B visit and verify B’s raw sample and report before adding more schedules.
