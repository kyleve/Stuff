# 02. Exercise sync failures and preserve regressions

**Status** `outline` · **Depends on** [01. Replay edits between two Where stores](01-two-store-replay.md) · [Series overview](README.md)

## Deliverable

Suppose A records a visit and B corrects it. On a fresh installation, the correction might arrive before the visit. What happens if Where reopens in between? If the report silently drops the correction, we want the test to show exactly when it disappeared. We also want a short test that fails on that revision and passes with the fix.

This phase takes the repeatable action lists from phase 01 and adds interruptions, retries and unusual delivery orders. It covers three requirements.

| Story | Requirement | What a developer can verify |
| --- | --- | --- |
| US-02 | R-04 | Each intended failure actually occurred. We checked both what was safe during the interruption and what recovered afterward. |
| US-03 | R-05 | The first failing sequence is saved. A shorter named test reproduces the same defect. |
| US-03 | R-06 | Ordinary tests run a small fixed set of cases. A developer can explore a larger bounded range of seeds on demand. |

The scope in X-01 through X-03 applies throughout. Use synthetic data, scripted locations and isolated stores in the test bundle. Live CloudKit, build settings and production test hooks are outside this phase. [Stories and scope](README.md#user-stories-and-requirements) · [Core test contract](../../Where/WhereCore/Tests/AGENTS.md) · [Where testing guidance](../../Where/Guidance/testing.md)

## Test ownership

Start with a real trace and measured runtime from phase 01. For every scenario below, identify which existing test can already reach the relevant failure and observe recovery. Count that coverage. Add a two-store test when the order of commits or deliveries across devices can change the answer.

For example, a single compatibility coordinator can already pause a read, lose a server response, fail to save a receipt and retry access. Two competing attempts to publish an account version need two coordinators sharing the same server record. Each installation still gets its own account-change stream and local receipt. Use the real `requireAccess` call to check what a writer or viewer can do. [Coordinator tests](../../Where/WhereCore/Tests/DataCompatibilityCoordinatorTests.swift) · [Scripted transport and receipt](../../Where/WhereCore/Tests/Support/DataCompatibilityTestSupport.swift)

Keep UI and backup regressions at the entry point where the user encounters them.

- Through `OnboardingFlowModel` in `WhereUITests`, deliver New York to B and Ontario later during setup. Check that B skips the picker and writes no regions. Retry a failed read. Then start with an empty read and deliver Ontario before Finish. B’s first selection must leave Ontario intact.
- In Settings, change New York’s color while Ontario arrives from A. Verify both changes survive. Exercise deliberate deselection separately and check that past and future GPS visits still resolve to Ontario.
- In the owning backup suite, verify that Merge keeps the phone’s conflicting manual day and reports the conflict. In Logged Days, check that deleting the manual entry preserves GPS corrections until Restore to GPS. Reuse the two-store replay if delivery order affects either outcome. Product fixes stay in the linked issues. [Onboarding and shared edits](https://github.com/kyleve/Stuff/pull/627)

## Steps

### Exercise failures that span two stores

The proposed `SyncFaultTests` should begin with explicit scenarios. Record the state while delivery is interrupted, the operation that failed or was rejected, and the state after recovery. An unused fault script, an unexpected throw or a schedule that runs out before reaching its target fails the test.

#### Can a correction arrive before its visit?

First create valid inputs. A records the GPS point. B receives it, corrects it with recording off, and sends the correction to A. Verify the report and the raw authors on both phones.

Now replay those same committed rows into an empty store. Deliver the correction first, hold back the device profiles and reopen before the sample arrives. The correction must survive the wait. Once the sample arrives, verify its effect on the report. Repeat a delivery and reopen again. A should remain the recorder and B the editor.

Existing cases cover missing source IDs, disagreement between evidence and assertion authors, and failures when reading raw backup data. Keep those as controls. [Correction tests](../../Where/WhereCore/Tests/SampleCorrectionCoordinatorTests.swift) · [Raw store checks](../../Where/WhereCore/Tests/SwiftDataStoreTests.swift)

#### Do reports and reminders catch up after a burst of imports?

Disconnect the phones and write a different entry on each. Both local edits must remain readable. Delay, reorder and retry the deliveries, then issue several import notifications together. Where can process multiple commits in one refresh.

Once delivery finishes, verify both reports retain both edits. Set the same clock and calendar on each phone. Use the existing scheduler and widget test doubles to wait for the expected final contents. [Persistent history tests](../../Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift) · [Service output tests](../../Where/WhereCore/Tests/WhereServicesTests.swift)

#### Which edit should win?

**A note or a single trip field.** Have both disconnected phones change the same value at known, different UTC times. Deliver the earlier edit first on one phone and last on the other. Repeat one delivery. Check that both retain the later original edit and its author. Run this against current behavior as soon as the fixture supports it.

Where can advance a stay’s stored revision timestamp past a known revision to keep revisions ordered. Include a case where this changes the apparent order. Compute the expected winner from the original times supplied by the trace. For an exact tie, require both phones to choose the same value and author. The existing revision-ID convention is a candidate tie-break.

Also edit different fields independently. Preserve both compatible edits and validate the resulting trip dates. Keep a failing reproducer with the finding and land the permanent regression with the product fix. [Shared-edit decisions](https://github.com/kyleve/Stuff/pull/627)

**Two replacements for the entire day.** Each phone independently records an authoritative account of Friday before seeing the other. Deliver both rows in opposite orders. The final reports must agree. On divergence, save both inputs, both computed days and their audit histories. Selecting a particular winner is the deferred product decision in Q-03. [Questions and decisions](README.md#questions-and-decisions)

### Exercise resets, removals and overlapping writes

#### Can old history reappear after a reset?

Where groups records into generations so it can tell which history still applies after Reset or backup Replace. Each new generation refers to its parents. Two phones can reset independently, leaving two latest generations, also called heads.

- Deliver a child before a required parent. Reading the incomplete history should throw `incompleteDataGenerationHistory`. Deliver the parent, then older rows. Verify that earlier history stays hidden.
- Start a writer, reset, then try to commit against the generation the writer originally saw. Expect `dataGenerationChanged`.
- Reset independently on both phones and deliver both heads. Until a later operation joins them, both stores should select the same empty synthetic generation. Rotate again. The new real generation must name both actual heads as parents, become active and keep earlier history invisible.

Give each generated ID a name in the trace when it is created. Within a run, compare the synthetic ID directly on A and B. Across runs, compare the named real heads and their effects because fresh UUIDs can differ. If UUID ordering itself triggers the defect, retain the actual committed rows and replay them through the external save used in phase 01.

#### What happens when a removed device reconnects?

Remove the target while it is offline. Start its controller’s change monitor before delivering the removal record. On reconnect, verify that the controller reports its terminal state and stops the scripted location source.

Deliver GPS samples from just before, exactly at and just after removal. The earlier sample remains visible. The target’s samples at and after the cutoff stay hidden from reports while remaining in raw history for the active generation. [Cutoff tests](../../Where/WhereCore/Tests/RecordingDeviceRemovalFilterTests.swift)

Perform backup Replace. Immediately verify that the removal record survived, **before** sending it again. Otherwise the retry could repair the very loss the test needs to detect. Sending the same removal again should have no effect.

In Core, retire the old controller and give its replacement a distinct installation identity. Rejoining should leave it idle until the user consents. A remote check-in cannot enable recording on the other phone. The UI suite already covers creation and persistence of this device-local identity. [Installation context tests](../../Where/WhereUI/Tests/InstallationRecordingContextStoreTests.swift)

#### Can a stale edit commit before the app hears about a change?

First throw between two writes inside `perform` and verify both roll back. Then pause a mutation based on a snapshot. Commit a separate change in the same generation before the paused operation saves. Hold back the notification about that external commit.

The paused operation should throw `WhereStoreReadConflictError.changedDuringTransaction`, discard its staged writes and preserve the external change. Read the current state before deciding whether to retry once.

### Exercise account compatibility

The server records the account’s required version. Each installation keeps a receipt recording what it verified. This creates two distinct failure points. The server can accept an update even if the recorder never receives the response, and the phone can see success but fail to save its receipt.

Use the existing compatibility examples to exercise the following cases. [Compatibility counterexamples](../../Where/Specifications/CompatibilityPublication/README.md)

- **Competing updates.** Let an eligible recorder advance the version while a viewer waits. Change the server record between a read and a conditional save. Test a successful refetch, then three successive conflicts. Only the eligible recorder may publish. The server version must never decrease. After repeated contention exhausts retries, block access until another refresh.
- **Uncertain publication.** Lose the response after a successful save. Separately fail the first receipt write after server success. That failed receipt cannot grant access. Verify that reading back the current version and saving matching evidence allows access.
- **Offline access.** Disconnect after verification and restart the viewer. When the server read is unavailable, an identified viewer can reopen with an exact verified receipt for this account. Check that unknown identity, a missing or foreign receipt, and a higher required version each prevent access.
- **Account change during a read.** Hold the response, then switch accounts or withdraw access. Deliver the old response. It must leave the withdrawal in force.

### Reopen stores without losing the conditions of the test

A restart should tell us whether Where can reconstruct its state. A reference to a pre-restart context could make an in-memory value appear durable. For these cases give each phone its own temporary database on disk with `cloudKitDatabase: .none`.

1. Stop services and subscriptions. Drop pending in-process operations and release references to the old store and container.
2. Keep the database file, queued deliveries, row identity mappings and the intended local installation data and receipt.
3. Open the same file with fresh store, context and subscriptions. Resolve local row references again. For a coordinator-only restart, recreate just the coordinator against its retained receipt and shared server.

Actual process termination and the timing of Apple delivery belong in signed device validation.

### Vary schedules and turn a failure into a permanent test

Once the explicit scenarios work, start the generator from a legal state and vary one or two interruption points per run. At each step check independently specified values or relationships. Expect both phones to agree only after every required batch has arrived, all holds have cleared and the reports have settled.

Prove the test reached its intended failure and recovery. For example, deliberately omit a delivery and check that the missing value is detected. Withdraw access and check that an incorrect grant would fail. If a required operation never acknowledges completion before the watchdog deadline, report a failure in the test setup.

When a run exposes a discrepancy, preserve enough evidence to debug it and verify a fix.

1. Save the original action list, seed, source revision, first failing step, violated expectation and actual and expected values. Replay twice from fresh stores. Investigate an unstable replay before attributing the defect to Where.
2. Shorten the trace by hand. Remove actions only while the remaining references make sense and the same discrepancy recurs. If that becomes costly, consider a bounded reducer that removes chunks and simplifies values. Keep the shortest reproducer it finds alongside the original.
3. Find or file the Linear issue with the synthetic reproducer. Turn the short trace into a named Swift test in the owning suite or `SyncRegressionTests`. State the expected behavior independently. Record the failure on the affected revision and the same test passing with the fix. Land the regression with the fix under normal review.
4. If a required case still fails or needs a policy decision, retain its evidence in Linear and the failing test on the working branch. Pause the dependent step. Independently passing groundwork can go through review. Preserve the expectation and require a passing suite before landing. If the trial finds no product defect, demonstrate the workflow with a temporary injected fault.

## Acceptance and verification

These are starting budgets and proposed test names. Refine them using phase 01’s measured cost. Run the following commands from the repository root.

**Failure coverage (R-04).** Run `./test --only WhereCoreTests/SyncFaultTests`, followed by `./test WhereCoreTests`. Confirm each intended fault fired, the exact expected error or effect occurred, and recovery and cleanup completed.

**Regression replay (R-05).** Substitute the actual test name in `./test --only 'WhereCoreTests/SyncRegressionTests/<namedTest>()'`, adjusting the suite if the owning test lives elsewhere. Both original and shortened traces must reproduce the same failure twice. Show the named test failing with the defect or temporary fault and passing after the fix or restoration.

**Default runtime (R-06).** Begin with the explicit scenarios plus at most eight fixed seeds and 24 actions per generated trace. Run two-store scenarios serially within each case. Measure the added suites three times on the same simulator with products already built. Record the median, slowest test and chosen limits. Aim for at most ten seconds of added warm execution. Reduce the number of random schedules first so the explicit cases still run.

**Larger local runs (R-06).** Verify the runner passes its documented `TEST_RUNNER_` inputs into the hosted test. The command below should report seeds 1000 through 1031. Repeating a selected seed should produce the same operations. Reject invalid ranges and counts above 256.

```sh
TEST_RUNNER_WHERE_SYNC_FUZZ_SEED=1000 TEST_RUNNER_WHERE_SYNC_FUZZ_COUNT=32 ./test --only WhereCoreTests/SyncFaultTests
```

Run `./test --all` once with no overrides. Confirm the default cases run in both the focused and full suites, and inspect the diff for synthetic inputs and isolated state (X-01 through X-03). Document exploration and replay in the WhereCore guide, including how to keep an explicit Swift trace across generator changes. [WhereCore testing](../../Where/WhereCore/README.md#testing)

## Recovery, decisions and execution

If verification stops, preserve the original trace and prior failure evidence. Cancellation must release held operations. Await observer shutdown and close containers before removing their temporary directories. Resume from the saved trace in fresh fixtures.

On November 29, 2026 we chose explicit actions for permanent regressions because the generator will evolve. On December 2 the review moved this phase from ready to outline. Its final design depends on the working trace and runtime from phase 01.

- [ ] Map each selected failure to its existing test owner. Identify the missing order of operations and verify that the test reaches it.
- [ ] Demonstrate replay, reduction and the regression before and after a fix.
- [ ] Measure the default suite, verify larger local runs and document usage.
- [ ] Review and publish verified work.

**Resume** after phase 01 supplies a copyable trace, two real stores and measured warm runtime. Use those results to refine this outline before implementation. Execution awaits authorization.
