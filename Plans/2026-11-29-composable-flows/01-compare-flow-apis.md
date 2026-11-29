# 01 — Compare three Swift flow APIs

**Status** — ready. No numbered prerequisites. [Requirements and exclusions](README.md) · [Swift sketches and shared design](api-sketches.md)

## Decision and bounds

Which API lets a reader find the whole onboarding route in one Swift file, including the decisions that select a branch? Compare an enum reducer (A), a typed transition table (B), and a coordinator that routes typed child outputs (C). B is the hypothesis. Each candidate gets the same nested regions flow, restore choice, recording screen and fake asynchronous finish. Use the same action script, input values and expected observations for all three.

Budget eight hours across the shared harness (two hours), each candidate (90 minutes), and comparison and cleanup (90 minutes). Use a temporary host Swift package. Production screens, stores, launch gates and the Flyover catalog stay outside the prototype.

## Method

1. From the repository root, record `git rev-parse HEAD` and `swift --version`. Read the existing [routing tests](../../Where/WhereUI/Tests/OnboardingFlowModelTests.swift), [selection and commit tests](../../Where/WhereUI/Tests/OnboardingRestoreSelectionTests.swift), [preview cancellation and isolation tests](../../Where/WhereUI/Tests/DeveloperOnboardingModelTests.swift), and [recovery tests](../../Where/WhereUI/Tests/OnboardingImportRecoveryModelTests.swift). Check the cold restart cases `coldCommittedOnboardingImportCompletesBeforeRestoreCanReappear` and `coldOnboardingRecoveryOpenFailureNeverFallsThroughToRestore` in [WhereLaunchTests](../../Where/WhereUI/Tests/WhereLaunchTests.swift). The [region screens](../../Where/WhereUI/Sources/Onboarding/OnboardingView.swift) supply the empty-selection and Back cases.
2. Create a private directory with `trial=$(mktemp -d)`. Initialize it with `swift package --package-path "$trial" init --type library --enable-swift-testing --name FlowTrial`. Give each candidate one client declaration. Share the fixture driver, a suspendable effect, and a fake durable receipt that survives creating a new flow. Keep candidate-specific support visible in the comparison.
3. Run `swift test --package-path "$trial"`. For each candidate, record the observed route, child output, capability calls and gate completions. Try attaching the restore-input projection to the fresh branch or passing a region selection to a restore-only input for each candidate and record the compiler diagnostic or runtime escape. Restore valid input and rerun. If an expected production route is disputed, run `./test --only WhereUITests/OnboardingFlowModelTests --only WhereUITests/OnboardingRestoreSelectionTests --only WhereUITests/DeveloperOnboardingModelTests` from the checkout and record the discrepancy.

## Acceptance traces

| Fixture and action | Expected observation |
| --- | --- |
| Fresh admission, advance, choose a region, finish customization | Intro → theme → pick → customize. The child returns its typed selection and the parent enters recording. |
| Open archive and choose a strategy, then continue from theme | Recording follows theme directly. The restore capability later receives that archive and strategy once. |
| Send Next with an empty selection, then select, advance and go Back | Empty Next stays at pick. Back from customize returns to pick with the selection intact. |
| Start with prior onboarding and local confirmation, then repeat with confirmation missing | First input skips onboarding entirely. Second enters recording directly with that installation and a verification purpose, without a region draft or archive. |
| Inject different device recommendations and recording capabilities into two roots | Each recording leaf sees its own recommendation. Finish on one root and deliver success twice. Only its capability runs, and its gate completes once. |
| Suspend Finish, send Finish again, close, reopen and deliver the old success | One effect starts. Close cancels it. The old reply cannot complete the new gate or present welcome. |
| Fail the import before commit, then explicitly choose an archive again | Return to intro with the failure, discard uncommitted selection and release its scoped access. The user can start another restore. No completion is emitted. |
| Deliver an import commit, then a setup failure and an attempted retry | The fixture retains its committed summary and emits the existing gate failure. A new invocation consults the simulated durable completion or pending acknowledgement before presenting onboarding. Import is called once. |
| Enumerate possible edges, then drive fresh and restore in separate isolated fixtures | Both theme branches appear in the inventory with their guards. Each fixture witnesses its own branch by sending actions. An unexercised edge remains possible and has no witness. |

## Decision and handoff

Score each candidate against R1–R4 using those traces. Count author-written route rows or switch arms, files needed for a new branch, duplicate IDs/guards, and unsafe casts in author code. Compare the optional [macro expansion](macros.md) against this handwritten baseline. Record where the topology lives, typed parent/child boundaries, injection seams, cancellation ownership, and any route or guard that a Flyover consumer must declare twice. Label missing, failed and passing evidence separately. The Flyover check consumes read-only edge descriptions and separately recorded witnesses. A consumer never invokes production capabilities to enumerate branches.

Recommend B if it passes the traces and exposes both conditional branches directly from the declaration. Prefer A or C if it meets the same requirements with fewer duplicated decisions or unsafe conversions, citing the exact declarations. If none qualifies or the timebox expires, record the first counterexample or missing measurement and leave the API choice open. Retain the comparison, representative compiler diagnostics, tool versions and command results here. If a candidate advances, attach its exact runnable Swift package, shared test inputs and witness assertions to the experiment PR at a pinned revision, and verify a fresh copy with `swift test`. Record the artifact link here before removing the temporary package copy. For a negative result retain the smallest reproducing counterexample.

**Progress and resume** — planning only. Await a separate execution request, then start at step 1. No experiment results have been collected.
