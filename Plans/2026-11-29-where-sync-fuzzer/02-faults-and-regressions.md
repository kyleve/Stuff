# 02. Exercise sync failures and preserve regressions

**Status** `ready` · **Depends on** [01. Replay edits between two Where stores](01-two-store-replay.md) · [Series overview](README.md)

## Deliverable

A bounded suite runs failure schedules against the real WhereCore coordinators and stores. A developer can replay a failure, reduce it to the actions that matter and run the resulting named test through the ordinary unit suite.

| [Story](README.md#user-stories-and-requirements) | [Requirement](README.md#user-stories-and-requirements) | Result |
| --- | --- | --- |
| US-02 | R-04 | Reach the failure and recovery boundaries below and check the state visible on each phone. |
| US-03 | R-05 | Preserve the first failing trace and promote a reproducible bug to a readable regression. |
| US-03 | R-06 | Run a small fixed corpus by default and a bounded seed range on demand. |

X-01–X-03 apply throughout. All input is synthetic. Use the test bundle, isolated stores, scripted locations, and injected receipts and transport. Live CloudKit, build settings and production test hooks are outside this deliverable. Follow the [Core test contract](../../Where/WhereCore/Tests/AGENTS.md) and [Where testing guidance](../../Where/Guidance/testing.md).

## Data flow and Swift sketch

```mermaid
flowchart LR
    Trace["01 trace and directed fault schedule"] --> Runner["Test runner"]
    Runner --> Store["Replica stores and WhereServices"]
    Runner --> Gate["DataCompatibilityCoordinator per phone"]
    Gate --> Transport["Shared scripted metadata and separate receipts"]
    Store --> Check["Contract checks at named steps"]
    Gate --> Check
    Check -->|failure and trace| Replay["Replay and reduce on fresh fixtures"]
    Replay --> Regression["Named Swift regression"]
```

```swift
// Proposed test-only interfaces. Trace, step scheduling and replica ownership come from 01.
let evidence = try await replay(trace) // Fresh world for each call.
if let failure = evidence.firstViolation {
    let reduced = try await minimize(trace, preserving: failure.signature)
    report(original: trace, reduced: reduced, failure: failure)
}
```

Use [ScriptedDataCompatibilityTransport and the receipt fake](../../Where/WhereCore/Tests/Support/DataCompatibilityTestSupport.swift) as starting points. Two coordinator instances need distinct account-change streams and receipt stores, one shared per-account version/revision, and independently selectable failures at read, conditional save, and receipt save. Hold/resume a specific call using an acknowledged barrier. Keep control-record changes and data delivery independently schedulable. Drive real `requireAccess` as the harness admission boundary. App scope teardown and push delivery have their own integration coverage.

## Steps

1. Add directed traces and their expected outcomes to `SyncFaultTests` in `Where/WhereCore/Tests`. Cover each row below with at least one observed intermediate state and a final assertion. A fired fault, rejected operation, and recovery each need a witness. Reject unused fault scripts, unexpected throws, and exhausted schedules.

   | Trace | Observable result |
   | --- | --- |
   | A makes a local edit offline. B edits another key. Delay, reorder and retry physical deliveries, then signal a burst of imports. | Local edits stay readable during the partition. Once all batches arrive, both reports retain both edits. Use the existing scheduler/widget spies with equal clock and calendar to await the final expected contents. Coalesced notifications can rebuild several commits at once. |
   | Each phone independently creates an authoritative overlay for the same day before seeing the other. Deliver both physical rows in opposite orders. | The resulting day must agree after complete delivery. Capture both input rows, projections and audits on divergence. With [stack #574](https://github.com/kyleve/Stuff/pull/577), also deliver a correction authored by B before the corresponding GPS sample from A. After both arrive, each phone must agree on the effective correction while preserving B as editor and A as recorder, including after duplicate delivery and restart. Choosing a new winner requires a domain decision. The test can demonstrate order dependence without choosing one. |
   | Save a generation child before a required parent, then deliver its parent and stale pre-reset rows. Exercise concurrent resets and join the two heads. Cross a captured writer generation with a reset. | An incomplete DAG throws `incompleteDataGenerationHistory`. A stale expected generation throws `dataGenerationChanged`. Conflicting reset heads yield the same empty synthetic generation on both phones. A subsequent rotation names both real heads, produces a real active generation and leaves earlier history invisible. Bind generated IDs to trace-local handles at creation. Compare the synthetic ID on A and B within each run. Compare the real-head handles and effective state across replays. If raw generated UUID ordering affects the failure, preserve the actual committed images and replay them at the external boundary. |
   | Queue a removal while the target is offline. After reconnect, deliver it alongside samples immediately before, at and after the cutoff. Retry the tombstone after a Replace, then rejoin. | Start the target controller’s change monitor before delivery. Observe its terminal runtime update and stopped scripted location source. Earlier samples remain visible, later samples stay in raw history while they belong to the active generation, and the removal remains present immediately after Replace, before redelivery. A repeated tombstone then changes nothing. In Core, retire the old controller and supply a distinct rejoining installation to the replacement. It remains idle pending explicit consent. The production sidecar creation and persistence are covered in [InstallationRecordingContextStoreTests](../../Where/WhereUI/Tests/InstallationRecordingContextStoreTests.swift). A remote check-in never enables the peer's recording. |
   | Throw between two writes inside `perform`. In a separate trace, hold a snapshot-based mutation and commit an external same-generation change before its save and before its notification. | The injected error rolls back both writes. The overlapping mutation throws `WhereStoreReadConflictError.changedDuringTransaction`, leaves the external commit intact and discards its staged writes. A fresh decision can retry once against current data. |
   | The recorder advances the version while the viewer waits. Select CAS conflict/refetch, three successive conflicts, a server save whose response was lost, and a receipt write failure after server success. | Only the eligible recorder publishes. The server version never decreases. Exhausted contention blocks until another refresh. A failed first receipt save cannot grant access. Successful readback and durable matching evidence admit the current version. |
   | Cut connectivity after verification, change account or withdraw admission during a held read, and restart a viewer with a foreign, missing or higher-version receipt. | An identified same-account viewer with an exact verified receipt can reopen offline on an unavailable read. An unresolved identity, foreign receipt or higher floor cannot admit the store. A stale completion cannot restore withdrawn access. |

2. Reuse [persistent-history fixtures](../../Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift), [service output spies](../../Where/WhereCore/Tests/WhereServicesTests.swift) and the [compatibility counterexamples](../../Where/Specifications/CompatibilityPublication/README.md). For a restart trace, use a separate temporary on-disk database with `cloudKitDatabase: .none` per phone, shut down services, release store/container references, and reopen the same file with a fresh store, context and subscriptions. Retain committed state, the transport’s queue and row-identity mappings, and the intended installation sidecars/receipt. Re-resolve local row references against the reopened store. Drop in-flight operations and subscriptions with the old scope. A coordinator-only relaunch recreates the coordinator against the retained receipt and shared server. This exercises reconstruction at an explicit boundary. Process termination and Apple delivery timing belong in device validation.
   Keep the fresh-setup defect [STU-356](https://linear.app/kve/issue/STU-356) as the first example of a finding that crosses module boundaries. Its fix needs a named test in `WhereUITests` through `OnboardingFlowModel`: import A’s two customized regions before B finishes, finish with B’s one-region draft, and verify both original picks, order and appearance. Also exercise import after the draft opens. Keep the production onboarding call in that regression. A Core-only test of `setPrimaryRegions` cannot distinguish an intentional removal in Settings from an inadvertent one during setup. The product fix remains in STU-356.
3. Pair deterministic scenario selection with a bounded generator that starts in a legal state and varies one or two fault boundaries per run. At each step check safety against independently declared expected values or relationships. Check cross-phone convergence only after all required batches are delivered, all holds released, and observed projections settled. An unacknowledged boundary at the watchdog deadline is a harness failure. Include a negative control with a deliberately omitted delivery or withdrawn access to demonstrate that each corresponding checker detects the defect.
4. Preserve the original versioned trace, seed, first violating step, invariant name, expected and observed semantic state, and source revision. Replay twice in fresh worlds. Reduce by deleting chunks and then individual steps and simplifying payloads, retaining causal references and the same invariant, triggering boundary and observed discrepancy. Skip invalid reductions. Cap attempts at 100 and retain the shortest reproducer found, even if no reduction works. If replay is unstable, keep the original and investigate scheduler/data nondeterminism before reporting a product defect.
5. For an observed bug, find or file its Linear issue with the synthetic reproducer. Turn the reduced trace into a named Swift test with explicit operations and independently justified expectations in the owning suite or `SyncRegressionTests`. Record a failing run against the affected revision and the same test passing with the fix. Keep the regression alongside the fix under normal review. Track an unresolved policy or unfixed defect with its replay evidence in Linear. If a required default witness finds a real divergence, keep the failing case on the working branch. Pause the dependent step until the fix and any needed policy decision can land with its regression. Keep independently verified groundwork reviewable. Do not land a known-red suite or bless the failing output to make it green. Demonstrate the workflow with a temporary injected fault if no real product bug is found.
6. Start with at most eight fixed generation seeds and 24 actions per generated trace, plus the directed witnesses. Run two-store scenarios serially inside a case. Measure the new suites with warm products on the same simulator three times and report their median and slowest test. Target at most 10 seconds of added warm test execution. Reduce random breadth before sacrificing a directed witness and record the measured bound. Document replay and exploration under [WhereCore testing](../../Where/WhereCore/README.md#testing). Use a named test containing a literal trace for durable replay across generator changes.

## Acceptance and verification

Run from the repository root. Names below are the proposed test entry points.

| Requirement | Check | Expected evidence |
| --- | --- | --- |
| R-04 | `./test --only WhereCoreTests/SyncFaultTests`, followed by `./test WhereCoreTests` | All directed witnesses reached, typed failures matched, injected side effects observed, recovery and teardown completed. |
| R-05 | `./test --only 'WhereCoreTests/SyncRegressionTests/<namedTest>()'` with the actual generated regression name | Original and minimized traces reproduce the same failure twice. The named test turns red against the defect or temporary negative control and green when restored or fixed. |
| R-06 | `TEST_RUNNER_WHERE_SYNC_FUZZ_SEED=1000 TEST_RUNNER_WHERE_SYNC_FUZZ_COUNT=32 ./test --only WhereCoreTests/SyncFaultTests` | The suite reports seeds 1000–1031. A repeated selected seed produces the same operation trace. Verify these inputs arrive inside the hosted test via the runner's documented `TEST_RUNNER_` prefix. Reject invalid ranges or counts above 256. Without overrides the suite runs the fixed corpus. |
| R-06, X-01–X-03 | Run the default `./test --all` once after focused verification. Inspect the measured suite results and change set. | Both bundled and focused runs discover the suite, the warm execution budget is recorded, and the change uses synthetic test data and isolated local state throughout. |

## Recovery, decisions and execution

If verification stops, preserve the original trace before minimization. Ensure barriers resume on cancellation, await shutdown of every observer, and remove each temporary directory after its containers close. Resume with that trace and a fresh world. Keep prior failure evidence when updating the generator or trace decoder.

2026-11-29 — The requested permanent regression path uses explicit actions, so a later generator change can preserve the test's meaning. The seed and timing limits above are initial engineering budgets subject to measurement.

- [ ] Implement fault schedules and deterministic reachability checks.
- [ ] Verify replay, reduction and the red/green regression workflow.
- [ ] Measure the default corpus, verify the local controls and document usage.
- [ ] Review and publish verified work.

**Execution record and outcome.** Implementation has not started. **Resume point.** After implementation is requested and plan 01 is complete, replay its baseline trace to establish the interface and record its revision before adding the first fault schedule.
