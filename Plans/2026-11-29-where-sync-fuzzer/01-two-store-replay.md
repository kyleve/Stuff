# 01. Replay edits between two Where stores

**Status** `ready` · **Dependencies** None · [Series overview](README.md)

## Deliverable

An ordinary `WhereCoreTests` run creates two isolated phones, writes synthetic days and GPS samples, schedules delivery, and checks what each phone can read. A developer can paste a failing trace into a named Swift test and reproduce it from two empty stores.

| Story | Requirement | Observable result |
| --- | --- | --- |
| US-02 | R-02 | Each phone has its own production SwiftData store, pending deliveries and remote-change source. |
| US-02 | R-03 | Both phones retain independent edits after reconnecting. The suite detects loss even if both phones show the same wrong result. |
| US-03 | R-05 | Generated and hand-written traces use the same interpreter. Explicit traces remain replayable after the generator changes. |

[X-01 through X-03](README.md) limit this work to synthetic test data and the existing test target. Live accounts, signed builds, CloudKit replication internals and production hooks are outside this deliverable.

## Context and constraints

The existing [store factory](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) accepts a test-owned container and a [scripted remote-change source](../../Where/WhereCore/Sources/Persistence/StoreRemoteChangeSource.swift). Its `simulateRemoteDayImport` helper runs a local upsert in the receiver's active generation. That helper is appropriate for consumer notification tests. Here the receiving context must preserve the source row's generation and distinguish an independent creation from repeat delivery of the same physical row. [SwiftDataStoreTests](../../Where/WhereCore/Tests/SwiftDataStoreTests.swift) already commit rows through an external context before a notification. Follow the [WhereCore test contract](../../Where/WhereCore/Tests/AGENTS.md) and [Where testing guidance](../../Where/Guidance/testing.md).

## Data flow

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

Start with an ordinary test in the existing bundle. Two separate `SwiftDataStore` instances and a short, explicit list of actions are sufficient. Only the test needs to remember a delivery that was withheld. Reuse the same action list for a named regression and a seeded run. The trace can be a Swift literal. A separate file format, decoder or production history recorder is unnecessary for this step. Introduce a test helper when the same action is used by more than one schedule.

## Steps

1. Start with A recording one synthetic GPS sample and B reading the sample and its region after delivery. Create one `SwiftDataStore.makeContainer(storage: .inMemory)` per phone, wrap each with the existing `inMemory(modelContainer:remoteChangeSource:)` factory and give each `WhereServices.forTesting` its own explicit `InstallationRecordingContext`. Use a fixed calendar, clock, synthetic values and distinct installation IDs. Drive `DayJournal.ingest` and `addManualDay` so production code stamps the recorder or manual-day editor. An imported observation retains A’s `recordingDeviceID`; an imported manual day retains its `changedByDeviceID` even with no note or audit. The persistence observer’s local transaction-author token identifies a store instance and cannot stand in for either installation. [DayJournal](../../Where/WhereCore/Sources/Journal/DayJournal.swift) · [Factory and actor example](../../Where/WhereCore/Tests/DayJournalTests.swift)
2. Read the committed value at the origin, then apply it on demand through a fresh external `ModelContext` on the receiving container. Schedule a scripted wake separately. Carry the source generation, payload and authors. Samples already have UUIDs. Give independently created manual rows distinct test handles only where an update, deletion or duplicate must address the same physical row. A receiver’s logical-day setter is unsuitable for this case because it reconciles by date. Keep successive versions of one physical row causal, ignore redelivery of an already applied event after a newer one, and vary the order of independent rows. Add pending work only after the originating commit succeeds, and mark a delivery applied only after the receiving save succeeds. Reuse the committed-row and remote-change examples from the [store tests](../../Where/WhereCore/Tests/SwiftDataStoreTests.swift).
3. Add directed schedules for independent offline writes on distinct days, independent additive creations for one day, reordered batches, duplicate delivery and rollback before commit followed by retry. For the ordinary lifecycle, A writes one manual entry, B receives it, A deliberately relabels the day with a different region and note, then removes the entry on a day without GPS points. After delivering the update and the deletion twice, B must first see the new value and then the absence. This fixture isolates row delivery from the separately planned Logged Days deletion behavior. An interrupted write stages two values in one `perform` and throws before save. Both stores must lack the failed effects and a retry must commit once.
4. At each checkpoint derive expected membership, payloads and authors from the actions the test requested and the deliveries that succeeded. Compare with the real report and raw values from `readSnapshot`. A bug that loses A’s sample on both phones must fail even if their reports agree. Keep checks for raw IDs and attribution where an archive, correction or consumer uses them. Permit wake coalescing and compare the observable final value after the signal. An observer ping by itself cannot establish preservation.
5. Vary the delivery order with the seeded generator from [FlightTrajectoryGenerator](../../Where/WhereCore/Tests/FlightTrajectoryGenerator.swift). Print the concrete operations, synthetic identities, clock values, delivery order, seed, first failing step, invariant and observed and expected values. A developer must be able to paste the trace into a named Swift test and replay it from fresh stores even after changing the generator. Preserve actual committed fields if a generated identity affects a winner. Incompatible whole-day overrides remain a divergence probe. [Plan 02](02-faults-and-regressions.md) expands the schedules and covers reduction to a permanent regression.

## Acceptance and verification

Run commands from the repository root during implementation.

| Requirement | Procedure | Expected evidence |
| --- | --- | --- |
| R-02, R-03 | Run `./test --only WhereCoreTests/SyncFuzzerTests --only WhereCoreTests/StoreRemoteChangeSourceTests`. | Every required transition has an executed witness. The receiver can read the committed batch before its wake. Existing external-author coverage passes. |
| R-03 | Locally suppress one expected incoming sample, then locally collapse independent same-day rows into one. Run the focused suite for each mutation and restore the adapter. | The first run reports the missing sample. The second reports the lost day assertion. Both identify the first affected step. Repeat the correct suite successfully. These controlled changes verify the checker itself and stay outside the product. |
| R-05 | Replay one emitted trace twice as a Swift literal from fresh stores and compare step evidence. With the first mutation active, repeat after changing which seed the generator would select. | Both replays retain the same projected state and the mutation fails at the same step. Commit a named passing literal regression case demonstrating the workflow. |
| R-02, X-01–03 | Run `./test WhereCoreTests` and `./swiftformat --lint`. Inspect the final diff and record default seed count, maximum steps and the focused suite's duration on the simulator. | The bounded corpus runs in ordinary unit tests. Fixtures and the interpreter live in test sources. |

## Recovery

On a failure, save the concrete trace before changing the generator. Replay it from fresh replicas and determine whether the first discrepancy is an illegal schedule, a faulty expectation or a Where defect. Keep a discovered defect reproducible and link it to its Linear issue. Preserve the failing case for the fix's regression test. A scope or product-policy decision returns to the overview before changing an expectation.

## Decisions and revisions

November 29, 2026. The requested unit-test coverage uses independent stores and an explicit trace. The checked-in [LifecycleKit fuzzer](../../Shared/LifecycleKit/Tests/LifecycleRunnerFuzzTests.swift) provides a precedent for fixed seeds and independent expectations.

## Progress and execution record

- [ ] Implement the replay format, replicas, delivery adapter and reference expectations.
- [ ] Add common-path witnesses and generated schedules. Verify replay, negative controls and normal bundle execution.
- [ ] Review and publish verified implementation and timing evidence.

December 2 review used the merged authorship model and removed the up-front trace decoder and per-record transport machinery from the first case. Preserve the concrete cross-phone sequence as the replay contract. Planning review covers design only. Implementation, checks and measured timing await authorization.

## Resume point and outcome

Begin with one explicit A-to-B sample write and delivery. Follow it from the origin's real commit to the receiver's raw sample and report assertions before adding more schedules. Implementation has not started.
