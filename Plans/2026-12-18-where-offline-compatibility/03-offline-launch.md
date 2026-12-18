# 03 — Open compatible history without waiting for iCloud

- Status: complete
- Depends on: [01 — Record access](01-record-access.md)
- [Overview](README.md#planning-horizon) · [STU-379](https://linear.app/kve/issue/STU-379)

## Deliverable

A returning traveler opens Where underground, checks a day, corrects it and reopens the app. The change should still be there. Their phone should also record an authorized location when woken without a visible scene. The account lookup might still be waiting when all of that finishes.

Today the launch gate and the code that prepares a session both ask for verification. The first can wait indefinitely before opening a store. Even if we skip that wait, the second can join the same pending request.

Build a reusable local compatibility check in WhereCore. Connect it to the launch and recording code **in tests only**. Use synthetic history, one writer and CloudKit disabled. Launch tests run in memory. A separate Core test reopens a temporary file to verify what persisted. No iCloud account or physical phone is needed. Users on this branch still get today's launch behavior.

[02](02-protocol-evidence.md#automated-findings) simulated an edit in an isolated store while the real launch waited. This phase must get the launch itself through both checks.

Two failures still prevent rollout. Where saves the last verification result in a receipt. If saving a later block fails, a restart can find the earlier success and admit the old account again. Another writer can also replace a row between our final check and save. Here the test supplies a previously verified installation and controls the writers. [03a](03a-production-handoff.md) must establish those guarantees for real data before enabling offline launch.

## Review focus

- [Which launches can proceed?](#which-launches-can-proceed) Can a missing identity result delay local work or accidentally permit a transfer?
- [What if the app missed an import?](#what-if-the-app-missed-an-import) Can a supported day hide an incompatible row elsewhere in the same history?
- [Exercise the launch path](#3-exercise-the-launch-path) Would the test still catch a second wait for identity after the first gate opens?

## Which launches can proceed?

Take the same test phone running a v6 reader. It last verified account A at v6 and has no signal. The examples change one condition at a time. The version a day requires describes the oldest reader that understands it. A new app can still write a day that v6 understands. A **binding** identifies the verified installation, environment, container, account and particular copy of the store. Replacing that file makes it a different store even at the same path.

A reset starts a new generation of history. Old days can still be on disk, but only days in the current generation contribute to reports.

| Illustrative change | Local result | Background recording |
| --- | --- | --- |
| None. The ID request never finishes or returns a temporary failure. | View, edit and reopen indefinitely | Continue if still authorized |
| Recording was turned off or Always permission was lost | Same access to history | No new passive samples |
| A day outside the visible month requires v7 and belongs to the current generation | Require an update for the whole session | Stop |
| The same day belongs to a generation retired by reset | Open the current history | Continue only with current authorization |
| The highest verified account requirement is 7, even with only v6 rows | Require an update for the whole session | Stop |
| The store was replaced, evidence is incomplete or the scan failed | Withhold access pending verification | Stop |
| A switch, restriction, sign-out or withdrawal is observed | Retire A immediately. Discard any late success for A. | Stop |

None of these cases grants sync, version publication or extension access. Even a subsequent match is only evidence for a future handoff. A lookup failure cannot turn A into a signed-out local user. [Q-01](README.md#q-01) accepts that a switch the phone has yet to observe may leave A's history visible locally. A previously verified local domain stays separate.

## What if the app missed an import?

Suppose a day requiring v7 reached disk, iOS killed Where before the notification, and a later v6 save became the most recent change. Looking only at that save would miss the incompatible day. Check the entire active history on each new opening, on return to the foreground and after an injected import. Keep [01's checks](01-record-access.md) at each operation too. A successful scan says what that opening contained during inspection. It cannot promise what another writer will do next.

The proposed order is the same for foreground and headless tests. The test starts a separate identity request and parks it before the first step.

| Owner | Before releasing the next step | On invalidation |
| --- | --- | --- |
| Process coordinator | Check the supplied binding, known account minimum and any contrary evidence | Revoke the old attempt before waiting for cleanup |
| Test bootstrap | Lazily open one isolated store for inspection | Drop an opening that returns late |
| Core store | Check metadata in one stable snapshot before feature reads | Discard a crossed scan and inspect again |
| Process coordinator | Match the result to the current attempt, opening and generation | A retired result can neither open nor close a replacement |
| Session | Read, edit and record under existing operation and consent checks | Mask history and stop ingestion before draining work |

A notification is a reason to check. It is unsafe as the only barrier. [Services](../../Where/WhereCore/Sources/WhereServices.swift) can start processing changes before [the session](../../Where/WhereUI/Sources/Model/WhereModel.swift) installs its compatibility observer. In these tests suspend use of the current decision **before** forwarding an injected import. Suppress outgoing effects. Real delivery, independently writing processes and delayed publications remain [03a work](03a-production-handoff.md#known-design-and-assumptions).

Keep the process responsible for finishing the rescan. [The compatibility monitor](../../Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift#L43-L95) tears down on a transition from allowed to blocked and then stops observing that scope. Going through the ordinary checking state first can lose the fact that a session needs retiring. While the rescan is pending, forbid reads, writes and recording, retain the owner of the prior session and keep the rescan independent of observer delivery. Resume only after a valid result. On failure, retire the old session even if the observer stopped.

## Steps

Work from the repository root. Keep one verified commit per step, including its tests and affected module documentation. Follow the [Where contracts](../../Where/AGENTS.md), [Core](../../Where/WhereCore/AGENTS.md), [launch](../../Where/WhereUI/Sources/Launch/AGENTS.md), [testing](../../Where/Guidance/testing.md), [test composition](../../Where/WhereUI/Tests/AGENTS.md) and [architecture rules](../../.bumper/RULES.md). Use the repository's Swift conventions, running-tests, SwiftData, Swift Testing and protocol verification guidance. Regenerate with `./ide --no-open` when adding sources.

### 1. Check every relevant family in one snapshot

In [SwiftDataStore](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) add an internal, nonmutating inspection of an already supplied opening. Reuse the outermost `readSnapshot` serialization and [CheckedRecordContext](../../Where/WhereCore/Sources/Persistence/CheckedRecordContext.swift) family validation. Refuse nested admission scans that would inherit staged or partial work. Keep raw models and contexts inside persistence.

1. Validate the immutable generation records before interpreting the graph. Use the existing resolver, including synthetic resets. Validate backup import receipts, recording profiles and removal records globally.
2. Check all nine generation-scoped families for the resolved generation. A missing generation means initial only. Factor out the existing generation-aware check before ordinary fetch filters. Fetching every unsupported row through the ordinary API would also reject inactive rows. Test that the checked types exactly cover `inspectorModelTypes` (13 today).
3. Return a value tied to the opening, resolved generation when known and inspected history. Separate supported, confirmed too new and indeterminate results. A legacy nil minimum means 6. Invalid minima, incomplete graphs and storage errors cannot establish compatibility. A row's requirement never raises the account minimum or names a publisher.
4. Check stability on **failure as well as success**. Today's snapshot closes only on normal return and a rejected context rethrows. Factor the same outer checks so a changed history head or generation discards a stale finding. A stable unsupported global graph record can require an update before generation resolution. Never guess that a scoped row is active when resolution fails.

Use [store tests](../../Where/WhereCore/Tests/StoreRecordCompatibilityTests.swift) for each family, malformed metadata, nil, duplicate rows, initial and retired generations, reset and a future row missed by a date predicate. Inject a sibling commit during inspection with the [temporary history fixture](../../Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift). This adversarial scan test is separate from the single-writer session. Assert no scan writes, repairs, feature decoding or persisted cursor. The durable checkpoint studied in [the model](../../Where/Specifications/CompatibilityCheckpoint/README.md) remains an optional [03a optimization](03a-production-handoff.md#known-design-and-assumptions).

### 2. Decide local use independently of identity

Keep the decision in [Core compatibility](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift). Give the local evaluator explicit inputs and a result usable only for the inspected opening. Production callers continue to require normal admission. [Today's receipt](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityReceipt.swift) lacks proof of store ownership and durable withdrawal. A test supplies that premise explicitly. Never manufacture a verified receipt, reinterpret an offline cloud admission as local storage, or let the result open a mirror.

- Before inspection require the binding, a verified account or local minimum, matching installation and store, and no contradictory evidence. Test missing, restored, mismatched, revoked and uncertain inputs. Hold first use for verification. Honor the highest known requirement for that origin. Model a v7-capable viewer on v6 as an evaluator input. It can still make ordinary v6 changes without publishing 7. Keep the real build version at 6.
- Give each attempt a distinct identity. Capture the authority epoch, opening and generation as they become known. Recheck after suspensions and at handoff. Cancellation, a new import or a replacement retires the attempt. For a changed snapshot retry once locally, then stay closed until a fresh trigger. A compatible result for A from before A → B → A remains stale.
- A caller can keep a journal or report reader after launch. Checking the session alone would leave those calls and GPS writes unguarded. Inject an access check scoped to the test opening at `readContext`, `readSnapshot` and `perform`. Validate again before returning results or saving. Allow only the inspector and fixture import to run while suspended. Keep those paths private to their owners. This controls test callers and cannot make a save atomic against an outside writer.
- On an active typed incompatibility from a checked read or write, prevent further work immediately, even when a nested caller or [GPS replay](../../Where/WhereCore/Sources/Location/LocationIngestor.swift) catches it. Report to the process owner outside the store's exclusive operation. Never await teardown under that lock. Keep an observed update requirement separate from a retryable failure. A later low account response cannot clear a row block.
- Extend [OfflineHandoffTests](../../Where/WhereCore/Tests/OfflineHandoffTests.swift) with deterministic barriers for the table, cancellation, a late failure, a stale success, and revalidation after recovery. Preserve the failed-withdrawal counterexample. If a restart sees only identical stale receipt bytes, it cannot infer that withdrawal succeeded or that access is safe.

Verify the restart separately in Core. In `StoreRemoteChangeSourceTests` use the existing temporary file with CloudKit disabled. Hold identity, inspect the opening, read a known day, correct it through `DayJournal.overrideDay` and tear down the store and decision owner. Reopen the same file with a new owner and a new pending lookup. Supply the same verified fixture binding. Require a new scan and read back the correction through a report. Repeat with a day requiring v7 written while closed, without a notification. Deny the first report. This checks persistence and a fresh decision within one test process. It does not simulate durable account withdrawal or an OS process kill.

### 3. Exercise the launch path

Exercise both [the launch gate](../../Where/WhereUI/Sources/Launch/WhereLaunchSteps.swift) and [scope resolution](../../Where/WhereUI/Sources/Model/WhereModel.swift). The second check needs the same decision and store as the first.

Extend [the existing test support](../../Where/WhereUI/Tests/Support/CompatibilityLaunchSupport.swift) with an explicitly injected test path through the process coordinator and the `WhereModel.forTesting` overload that accepts `makeBootstrap`. Let `CompatibilityLaunchBootstrap` prepare the isolated store for the [launcher](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift). Use `makeLauncherForTesting` and the actual launch steps. Inject the local decision at both checks and on test reactivation. Keep the held identity task outside the work awaited by these checks. Avoid a preinstalled session or a second launch implementation. In the injected coordinator only, bind `requireAccess` and scope rechecks to the inspected test opening. Keep the production opener unreachable and never pass this decision to the production storage selector.

[A real scope](../../Where/WhereUI/Sources/Model/WhereScope.swift) currently treats a cloud account as syncing and permits version publication. The [demo implementation](../../Where/WhereUI/Sources/Compatibility/ScopeCompatibilityEvents.swift) drops changes and never revokes access. Inject test-only scope events that keep A's identity, forward import and removal events and check the active opening and attempt on every access. Require `syncsWithICloud` and `permitsVersionPublication` both false. Assert that no share author or extension grant is written.

Keep [consumer tests](../../Where/Guidance/testing.md) on `SwiftDataStore.inMemory()` with `ScriptedStoreRemoteChangeSource` for import cases. Never use the production App Group path, even via `.localOnly`. Reuse the inspected opening, check the attempt again after import recovery and before session start, and reject early enough to avoid service reads on failure. Inject isolated preferences, installation context, receipts and outbox, one `ScriptedLocationSource` and inert external services. No live sensors, schedulers, account calls or shared files.

In [WhereCompatibilityModelTests](../../Where/WhereUI/Tests/WhereCompatibilityModelTests.swift) pair each candidate with the unchanged `stalledIdentityPreventsColdLaunch` control. After seeding, count every identity request. The transport holds only its first lookup, so a second lookup could accidentally succeed. Fail the test on a second request. Require the original lookup still pending through both checks, return to foreground and import. Assert progress **before** releasing the hold or advancing any timer. Count openings, starts, reads of the remote version, advances and external effects.

- Open in the foreground, read a known day through a report, change it through `DayJournal.overrideDay`, then return to the foreground. Mirror [runtime activation](../../Where/Where/Sources/RegularApplicationRuntime.swift#L271-L287) in the test. Set foreground, call `enterForeground`, explicitly refresh compatibility and check `isBlocking` before `appBecameActive`. Assert a fresh scan before activation, one opening for the session and the corrected report. Setting foreground alone only schedules polling. Use the same day and correction as the Core restart test.
- In a separate run start with a location wake and no scene. Supply existing On consent, an active device and Always authorization. Buffer an eligible scripted observation before launch finishes, with identity still held. After registration read back exactly one sample from the store. Repeat with Off, lost permission, removal, a pre-reset sample and a retired recorder. Preserve the existing [device](../../Where/WhereCore/Sources/Devices/AGENTS.md) and [location](../../Where/WhereCore/Sources/Location/AGENTS.md) rules.
- Inject the Core verdict for an incompatible day at startup. In a compatible session inject a day through `simulateRemoteDayImport`, signal the scripted source and verify the rescan before reuse. Hold the rescan, attempt a report and an edit through retained services and deliver a passive sample. Require no report and no committed edit or sample during the hold. Complete once with a supported result and confirm work resumes. In another run inject a newer requirement and confirm retirement releases the session and store. Only Core tests should write raw incompatible rows.
- Separately interrupt a held scan, opening and session handoff. Deliver stale results after replacement. A blocked launch exposes no business data. An invalidated active session masks history, stops recording and cannot restart from a late callback. Reopen only with a new valid decision.

## Acceptance and verification

Run from root. Use test barriers for ordering and a bounded test failure if progress stalls. A timeout must never unlock the session.

| [Stories](README.md#user-stories) and [requirements](README.md#requirements) | Evidence required for this part |
| --- | --- |
| US-01 · R-01, R-04 | Both launch paths finish with identity held. The same edit survives reopening in Core. Only an eligible recorder adds the sample. The shipping control opens zero stores while waiting. |
| US-02, US-04 · R-02, R-03 | The complete active set is checked. A missed import, crossing change or stale result cannot yield an unsupported report or a grant. Retired rows alone do not block access. |
| US-02 · R-04, R-05 | Wrong or uncertain ownership denies access. Active incompatibility ends the session even after a caught error. No partial edit, false update reason or old callback affects the next opening. |
| [X-01–04](README.md#not-required-and-explicitly-avoided) | No read-only mode, expiry, hiding incompatible records, publication, export, extension grant or production startup change. Inspect the diff and require zero remote version reads, advances and transfers in the candidate. |

1. Run `./test --only WhereCoreTests/SwiftDataStoreTests --only WhereCoreTests/StoreRemoteChangeSourceTests --only WhereCoreTests/OfflineHandoffTests --only WhereCoreTests/DataCompatibilityCoordinatorTests`. Then `./test --only WhereUITests/WhereCompatibilityModelTests --only WhereUITests/WhereLaunchTests --only WhereTests/WhereRuntimeActivityTests`. Finish with `./test --only WhereCoreTests`, `./test --architecture-only` and `./swiftformat --lint`. Record per-suite outcomes. Preserve the known `commitAfterHistoryCheck` failure explicitly. A green run with that expected issue still cannot certify an atomic save.
2. Repeat [01's 8,760-sample setup](01-record-access.md#progress-and-resume-point) with the full scan. Record build, runtime, device, first and repeated times, rows and verdicts. The previous 24-hit query did different work. Report cost separately and leave incremental caching for measured need.
3. Check `./tla-check --list`. Revisit [CompatibilityCheckpoint](../../Where/Specifications/CompatibilityCheckpoint/README.md), [Refresh](../../Where/Specifications/CompatibilityRefresh/README.md), [Lockout](../../Where/Specifications/CompatibilityLockout/README.md), [Handoff](../../Where/Specifications/CompatibilityHandoff/README.md) and [store serialization](../../Where/Specifications/StorePerformSerialization/README.md). Run `./tla-check CompatibilityCheckpoint`, `./tla-check CompatibilityRefresh`, `./tla-check CompatibilityLockout`, `./tla-check CompatibilityHandoff` and `./tla-check StorePerformSerialization`. Record source mapping, bounds, verdicts and traces. Retain the offline progress witness, the stalled-ID, unchecked-read and adjacent-save failures and the existing safe cases under their stated assumptions.
4. Map the full rescan and stale-attempt cases to those models. If no model covers the new ordering, extend the closest model and its README with a bounded case for two openings, one replacement and a late completion. Check that a retired result cannot affect the replacement and that a compatible local launch can finish with identity stalled. Include a broken variant that accepts the retired result despite replacement and require the checker to expose it. Replay the trace in Swift. Do not claim a durable checkpoint or atomic effect from this fixture.

## Recovery

Release held tasks and join observers before deleting only the fixture directory. If any real storage or transport is reached, stop, preserve a sanitized trace and correct the test boundary before rerunning. For an unexpected result record the schedule and last verified step. Recreate fresh fixtures and repeat affected checks. Keep production behavior unchanged if any step remains unresolved.

## Progress and resume point

December 18 · The owner requested build planning. This split uses the [completed automated evidence](02-protocol-evidence.md#automated-findings) while live checks remain paused. [Q-04](README.md#q-04), [Q-06](README.md#q-06) and [Q-08](README.md#q-08) still govern [03a](03a-production-handoff.md). Execution requested against revision `7b914bef-66f8-4128-b9bf-7e68d5a2baeb` on PR #738.

- [x] Build the full local inspection and verify family coverage.
- [x] Exercise the local decision, invalidation and recovery.
- [x] Demonstrate the foreground and headless journeys, record checks and costs, review and publish.

**Step 1 · December 18.** The store resolves the generation graph and checks each family in the schema. A crossing commit discards a success or a rejection, including an unsupported graph record. `./test --no-generate --only WhereCoreTests/SwiftDataStoreTests --only WhereCoreTests/StoreRemoteChangeSourceTests` ran 85 tests on iPhone 17 / iOS 27.2 Simulator. The only known issue was `commitAfterHistoryCheck`. This count includes a temporary timing test, removed after measurement. The focused rerun passed all 84 remaining tests with the same known issue.

In Debug on Xcode 27.2, the full scan of a temporary file containing 8,760 hourly v6 samples starting January 1, 2025 UTC returned the initial generation four times. The first run took 38.99 ms and repeats took 38.44, 37.42 and 37.16 ms (median across all four 37.93 ms). This measures inspection only. [01's timings](01-record-access.md#progress-and-resume-point) measured a filtered sample query.

**Step 2 · December 18.** Built on `52a329d8c`. Recreated the coordinator and reopened a temporary file with identity held. The January 2 correction from New York to France survived. An incompatible import outside the report year denied the next report before feature reads. A held save lost access, a caught GPS failure reached the coordinator and an upgraded viewer preserved v6.

Independent review found a stale minimum could lower a previous account requirement, a cancelled check could report an upgrade, a caught rotation could commit staged deletes and a closing graph failure could escape retirement. All four regressions failed before correction and passed after. Also bound store calls to the inspected opening and kept notification tasks outside the caller's transaction.

After `./ide --no-open`, the step 1 command with `--only WhereCoreTests/OfflineHandoffTests --only WhereCoreTests/DataCompatibilityCoordinatorTests --skip-architecture --skip-host-tests` ran 126 tests in four suites per Swift Testing, including the known failure.

**Step 3 · December 18.** Built on `213e20be8`. The [launch tests](../../Where/WhereUI/Tests/WhereCompatibilityModelTests.swift) parked one scripted identity lookup. The shipping control opened zero stores while it waited. With isolated inspection enabled, the foreground test read New York, saved France and read France after a fresh foreground scan. Overlapping launch checks shared one opening. A location wake without a scene stored exactly one eligible sample. Recording off, lost permission, removal, reset and retirement prevented ineligible samples. The isolated path made no second lookup, remote version read, advance or receipt write. It had no sync service or publication rights.

An early sample exposed a race. Suspending the store before pausing ingestion let a sample reach the retry queue before the observer reacted. The regression test failed with both import outcomes. Now the test pauses ingestion before applying the import. While inspection waits, retained services cannot report, edit or queue a sample. Stopping the observer leaves the rescan running. A compatible result rechecks permission before resuming. An incompatible result retires the session. Late results after replacing an opening, scan or pending session cannot start the old session.

`./tla-check --list` and `./tla-check CompatibilityLocalInspection CompatibilityCheckpoint CompatibilityRefresh CompatibilityLockout CompatibilityHandoff StorePerformSerialization` matched all 76 expected outcomes. [CompatibilityLocalInspection](../../Where/Specifications/CompatibilityLocalInspection/README.md#checked-schedules) exhausted two guarded cases, caught five broken variants and witnessed four orderings. Swift exercises a late success and a late failure after replacement. The other 65 checks include the offline witness, stalled lookup and competing save. These bounded checks assume one controlled writer for local launch and an ordered import. They provide no guarantee for a second writer or a real CloudKit transfer.

**Combined verification · iPhone 17 / iOS 27.2 Simulator.** `./test --no-generate --only WhereCoreTests --only WhereUITests/WhereCompatibilityModelTests --only WhereUITests/WhereLaunchTests --only WhereTests/WhereRuntimeActivityTests --skip-architecture` passed the host checks and had no unexpected Swift failures. Swift Testing reported 1,070 Core tests in 132 suites, 32 compatibility tests, 21 launch tests and 8 runtime tests. Two opt-in fixture utilities skipped. The known `commitAfterHistoryCheck` issue reproduced. After the final history check a concurrent v7 commit was still erased by a v6 delete. The [release blocker](README.md#q-08) remains open.

The first combined run stopped when the architecture check hit its 60-second configuration timeout. `BUMPER_EVALUATION_TIMEOUT_SECONDS=240 ./test --architecture-only` passed all 36 rule tests with no architecture violations. `./swiftformat --lint`, `./sync-agents --check` and `git diff --check` passed.

**Delivered on [PR #738](https://github.com/kyleve/Stuff/pull/738)** · [inspection](https://github.com/kyleve/Stuff/commit/52a329d8c57cb406c52b576045bb74b0895edbb6) · [local decisions](https://github.com/kyleve/Stuff/commit/213e20be828f4669dca94b2ebe710af2103c9c06) · [launch and model checks](https://github.com/kyleve/Stuff/commit/54b4ed672c6f3934a02c7963b17789f7b6e0c4b4). Independent review rechecked the store and launch fixes. The production gate and separate zone remain in place. Resume [02](02-protocol-evidence.md#simulator-preparation) only on request with a dedicated test account. [03a](03a-production-handoff.md) and [04](04-device-publication.md) still need evidence for real transfers, durable withdrawal and competing writes.
