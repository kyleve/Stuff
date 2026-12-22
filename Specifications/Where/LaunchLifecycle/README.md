# Headless launch and scene activation

Can scene activation interrupt cleanup, retry a failed node, or publish a teardown
value as the result of launch? The [PlusCal model](LaunchLifecycle.tla) checks
these races in [LifecycleRunner](../../../Apple/Shared/LifecycleKit/Sources/LifecycleRunner.swift).
It compares the runner at [`76a45f13e`](https://github.com/kyleve/Stuff/blob/76a45f13e48596744e4b9e444030de4cf37c3bc4/Apple/Shared/LifecycleKit/Sources/LifecycleRunner.swift)
with the design where the launch attempt owns its memo and teardown keeps its task
through activation. Recheck the mapping and results if these boundaries change.

## Correspondence

[RegularApplicationRuntime](../../../Apple/Apps/Where/Where/Sources/RegularApplicationRuntime.swift)
promotes the runner when a scene activates. A compatibility lockout can request
[teardown](../../../Apple/Apps/Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift)
while still headless. The shared ID and teardown gate exercise legal LifecycleKit
plans, independent of the IDs and gates in Where's current plans.

| State or action | Main-actor boundary |
| --- | --- |
| `foreground`, `promotedFrom`, `EnterForeground` | The first `enterForeground()` publishes the new reason. We record the previous state to check reachability. Later activations do nothing. |
| `drive`, `pending` | The task owning the plan and its suspended work. `ready` and `failed` distinguish the published phase. `draining` waits for a superseded operation before running the replacement. |
| `Walk`, `CompleteLaunchStep` | Start or skip a launch step, then separately handle its return or throw. A late success can reach the same attempt's memo during cancellation. A superseded throw cannot publish failure. |
| `memo`, `runs`, `result`, `failed` | Two output origins, successful run counts per attempt, the origin of the value published in `.ready`, and a record that a current node has thrown. The second launch step passes the first value through. |
| `capture`, `FinishCapture` | [WhereLaunch](../../../Apple/Apps/Where/WhereUI/Sources/Launch/WhereLaunch.swift) schedules [CaptureTodayStep](../../../Apple/Apps/Where/WhereUI/Sources/Launch/WhereLaunchSteps.swift) only in the foreground. Scheduling and ready publication share a model step. The detached child can still be pending at ready. |
| `BeginTeardown`, `teardowns` | From a drained ready launch, `teardownErased` takes ownership and starts an erase that shares the first launch step's ID. The counter bounds reset requests. |
| `CompleteTeardownWork` | Separate returns for erase, a gate resolution and child drainage. On success the same task becomes a launch with a new memo and the latest reason. Activation leaves teardown's gate and remaining work in place. |
| `Idle` | A ready or failed runner can rest indefinitely. |

## Properties and limits

`TypeOK` checks the finite domains. `SingleDrive` checks that pending work matches
the drive, assuming cancel-and-drain serialization. `MemoNoDoubleRun` permits at
most one success per launch step per attempt. `FailureIsTerminal` preserves failure
through activation. `PromotionPreservesTeardown` allows promotion to cancel only
launch work. `LaunchOwnsResult` checks the origin of the ready value.
`UndeterminedNoCaptureToday` and `ForegroundSchedulesCapture` check scheduling.
Readiness has no dependency on capture finishing.

The model starts with an admitted headless launch. Repeated `run()` calls join
the task. It allows zero or one promotion and up to one or two serial teardowns.
`EventuallySettled` requires eventual stable ready or failure, conditional on
weak fairness for the runner and the modeled completions. This assumes suspended
work eventually returns, including cancelled steps, external gate resolution
and child drainage. No fairness forces activation or a reset.

This excludes overlapping reset requests, resets during launch or after failure,
launch gates, detached failure reporting, actual
side effects, and UI scheduling. The model abstracts task creation and the
handoff after draining. A current step or gate throwing `CancellationError` follows the
ordinary failure transition. Only cancellation of the drive is supersession.
The model does not check every possible Swift task interleaving.

## Controls and results

**Falsified at `76a45f13e`.** Three controls isolate the original failures in
`Apple/Shared/LifecycleKit/Sources/LifecycleRunner.swift`.

- A headless step throws (lines 308–310). Activation (166–169) starts another
  launch (227–237), replacing the terminal failure.
- Teardown starts an erase (193–211). Activation cancels that task (228–233)
  before cleanup finishes.
- The cancelled erase still returns and writes the shared ID (296–298).
  Cancellation skips the clearing at 213–216. The replacement reads the erase
  value (285–287), skips the launch producer and publishes the wrong result (248).

The synthetic `Broken.cfg` drops the launch memo on promotion, repeating a completed
step. The three reachability controls deliberately reject reachable current states
to demonstrate that the checked paths are present.

**Verified for these model bounds and assumptions.** Both current configurations
exhausted without invariant, temporal-property or deadlock errors. The results
apply to the model. Swift regression tests check the corresponding runner paths.

| Configuration | Max teardowns | Expected result observed | Generated / distinct | Depth |
| --- | ---: | --- | ---: | ---: |
| `Broken.cfg` | 1 | Violates `MemoNoDoubleRun` | 25 / 20 | 6 |
| `BeforeFailure.cfg` | 1 | Violates `FailureIsTerminal` | 14 / 11 | 4 |
| `BeforeTeardown.cfg` | 1 | Violates `PromotionPreservesTeardown` | 42 / 28 | 8 |
| `BeforeMemo.cfg` | 1 | Violates `LaunchOwnsResult` | 97 / 70 | 12 |
| `FailureReachability.cfg` | 1 | Activation reveals failure | 14 / 11 | 4 |
| `GateReachability.cfg` | 1 | Activation preserves the parked gate | 48 / 32 | 9 |
| `RelaunchReachability.cfg` | 1 | Relaunch after gate promotion reaches ready with capture pending | 127 / 84 | 16 |
| `Current.cfg` | 1 | Pass | 149 / 92 | 18 |
| `Repeated.cfg` | 2 | Pass | 261 / 161 | 27 |

[LifecycleRunnerTests](../../../Apple/Shared/LifecycleKit/Tests/LifecycleRunnerTests.swift)
checks the original error identity, run counts, late throws and detached readiness.
[LifecycleRunnerResetTests](../../../Apple/Shared/LifecycleKit/Tests/LifecycleRunnerResetTests.swift)
pauses a shared-ID erase and a gate across promotion, then checks cleanup,
result ownership, terminal teardown failure and a promotable fresh launch.
[WhereLaunchTests](../../../Apple/Apps/Where/WhereUI/Tests/WhereLaunchTests.swift) checks the foreground work.

Run `./tla-check LaunchLifecycle` from the repository root. The [manifest](manifest.json)
uses PlusCal 1.11 and TLC2 2.19 (`5a47802`) from tla2tools 1.7.4, SHA-256
`936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`,
with Eclipse Temurin 21.0.8+9. The wrapper keeps translated copies and logs in
ignored `.build/tla/runs/` directories.
