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

Each test owns the trace, both replicas and their queues. `SwiftDataStore`, `ModelContext` and `ScriptedStoreRemoteChangeSource` already exist. The interpreter, row mapping and expected state below are proposed test code. Only immutable values cross isolation boundaries.

```swift
struct SyncTrace {
    let version: Int
    let seed: UInt64
    let steps: [Step]
}
enum Step {
    case write(Phone, Write), abortBeforeSave(Phone, Write)
    case deliver(Phone, [EventID]), notify(Phone), checkpoint
}
// Each replica owns a separate container, store, source and local row-ID mapping.
// The runner compares independent expectations with production reads after each step.
func replay(_ trace: SyncTrace) async throws -> RunEvidence
```

## Steps

1. Add the trace and fixture under `Where/WhereCore/Tests/Support/` and a `SyncFuzzerTests.swift` suite. Reuse the seedable random generator in [FlightTrajectoryGenerator](../../Where/WhereCore/Tests/FlightTrajectoryGenerator.swift), extracting it into test support if needed. Record the trace format version, fixed calendar/time zone, source phones, logical times, UUIDs, synthetic values and delivery order. Assign stable event IDs and separate physical row IDs for the trace. Order decisions explicitly, including selection from collections. A pasted literal takes precedence over generation and starts from empty replicas.
2. For each phone, create a container with `SwiftDataStore.makeContainer(storage: .inMemory)` and wrap it with `inMemory(modelContainer:remoteChangeSource:)`. Use `store.perform` with `add(sample:)`, `setManualDay` and `clearManualDay`. For affected keys, retain the origin’s physical row mapping before the operation. Give each replica a distinct installation ID. On a build containing [stack #574](https://github.com/kyleve/Stuff/pull/577), stamp the GPS recorder and manual-day editor through their normal write paths and read these roles independently from the stored values. An imported row retains the origin’s ID on either phone. After success, read the committed values, emit insert/update images for surviving changed rows and explicit deletes for removed physical rows. Only promote a candidate batch after the originating transaction commits. A trace write that throws inside `perform` after staging its rows must leave the origin unchanged and enqueue nothing. Retry the same logical write and verify one committed effect.
3. Deliver a selected batch through a fresh external `ModelContext` on the receiving container. Resolve the trace's physical row ID to that replica's own row, apply the source values and original generation, and save once. Preserve causal order for successive versions of a single physical row. Reorder independent rows and batches freely. Model an explicit retry of an older event without applying a stale version over its successor. Distinct physical rows may share a calendar-day key. A repeated delivery of the same event has one durable effect. Advance delivered-event bookkeeping only after a successful save. Drive the receiver's notification separately via `yield()`. Read projections directly at checkpoints. Observe a bounded stream acknowledgment for the notification sentinel, allowing coalesced signals.
4. Start with explicit witnesses for an empty peer receiving a day and a sample, independent offline edits in both directions, two additive assertions created independently for the same day, reordered independent batches, a repeated batch and a write aborted before save followed by retry. Include a single-writer lifecycle: A creates a manual day, B receives it, A edits the regions and audit, B receives the update, then A clears the day. Deliver the deletion twice. B must see the new value after the edit, then see the day absent after both deliveries. Use the same physical row identity throughout. Record the steps that actually exercised each transition. Run a small fixed seed set over legal schedules in the normal suite. Use fixed synthetic coordinates with a known attribution and independently specified report days. Competing authoritative assertions have no selected winner in this plan.
5. Derive per-phone expectations from the trace command payloads, scheduled successes and deliveries. Read raw sample IDs, payloads and multiplicity, manual day rows and audits through `readSnapshot`, then compare visible day/region membership through the production report reader. Compare ordered values only where order is contractual. While partitioned, each phone sees only its committed and delivered data. After draining every pending event, both must match the expected union. Repeat under another valid order of independent deliveries. Attach the full copyable synthetic trace, first failing step, invariant, affected phone and expected/observed values to each failure. [Plan 02](02-faults-and-regressions.md) expands fault coverage and minimizes bug traces.

## Acceptance and verification

Run commands from the repository root during implementation.

| Requirement | Procedure | Expected evidence |
| --- | --- | --- |
| R-02, R-03 | Run `./test --only WhereCoreTests/SyncFuzzerTests --only WhereCoreTests/StoreRemoteChangeSourceTests`. | Every required transition has an executed witness. The receiver can read the committed batch before its wake. Existing external-author coverage passes. |
| R-03 | Locally suppress one expected incoming sample, then locally collapse independent same-day rows into one. Run the focused suite for each mutation and restore the adapter. | The first run reports the missing sample. The second reports the lost day assertion. Both identify the first affected step. Repeat the correct suite successfully. |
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

Planning review covers design only. Implementation, checks and measured timing await authorization.

## Resume point and outcome

Begin with one explicit A-to-B sample write and delivery. Follow it from the origin's real commit to the receiver's raw sample and report assertions before adding more schedules. Implementation has not started.
