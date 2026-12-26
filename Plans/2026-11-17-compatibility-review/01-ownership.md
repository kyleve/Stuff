# 01 — Explicit lockout and startup ownership

- Status: complete
- Depends on: none
- [Overview and decisions](README.md) · US-01 and US-02, R-01–R-06, X-01–X-03

## Summary

Retrying as soon as the map disappears can leave two sets of recording services running.

1. **Let a device request location permission before opening history.** An eligible recorder can advance the shared version first.
2. **Hide history and stop recording on loss of access.** Retry waits for the old services to shut down before opening a replacement.

## Data flow

The first review kept the existing coordinator and launch runner. It moved location permission to the installation and made startup responsible for the lifetime of each store. This diagram follows a real installation through one loss of access. It omits the separate CloudKit record and receipt checks.

```mermaid
flowchart TD
    Choice[Installation consent and location permission] --> Check[Check compatibility]
    Check -->|Allowed| Open[Open one scope and start a session]
    Check -->|Blocked| Wait[Keep history closed]
    Open -->|Access withdrawn| Hide[Hide history and stop recording]
    Hide --> Drain[Wait for work holding the old store]
    Drain --> Release[Release the scope and location source]
    Release --> Check
    Wait -->|Retry or new evidence| Check
```

### What needs to work before the first open?

The [regular runtime](../../Where/Where/Sources/RegularApplicationRuntime.swift) creates one coordinator and one [installation location owner](../../Where/WhereUI/Sources/Launch/InstallationLocation.swift). The first review made the compatibility monitor a required argument to both model initializers. Today the [model and its test factories](../../Where/WhereUI/Sources/Model/WhereModel.swift) still require it.

The permission flow and real store assembly use the same location source. Once retirement releases it, the next scope gets a fresh source because a canceled location stream cannot be reused.

The [compatibility tests](../../Where/WhereUI/Tests/WhereCompatibilityModelTests.swift) count opens. In the recorder example, permission starts undecided. Granting it lets the test advance the shared version from 1 to 2 with **zero** opens. Resolving the scope then opens the store exactly once. Looking for existing history and finishing onboarding still require access.

Where [ignores demo events](../../Where/WhereUI/Sources/Compatibility/ScopeCompatibilityEvents.swift) when deciding whether to publish, check remote changes or mark a real device as removed. A test gives demo Always permission and checks that the shared version stays at 1. Review also caught a manual demo request that could mark onboarding complete after Where refused activation. The caller now checks whether activation succeeded.

### Who waits for the old store?

Previously, a caller had to reconcile an optional opening task, a counter and the current scope. [WhereStartupState](../../Where/WhereUI/Sources/Model/WhereStartupState.swift) keeps the resource with the phase that can use it. The persisted onboarding preference answers a separate question about what the person has already completed.

| State | What the model owns |
| --- | --- |
| Preparing | The object that can assemble a scope once access permits it. |
| Opening | That same object and one identifiable task shared by callers. |
| Open | A scope that is ready to use. |
| Running | A session that owns the scope. |
| Retiring | A task finishing the previous state’s work. New callers can wait for it. |
| Locked | No store or opening task. The compatibility monitor can still recover. |

Canceling an opening cannot interrupt a SwiftData call already in progress. [Bootstrap](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) waits for it. Review caught two ways a late result could cause trouble. Each caller sharing an open needs to check access when it resumes. If the open failed, that caller may clear only the opening it waited on.

The [next review](../2026-11-17-compatibility-access/01-unified-access.md#why-a-successful-open-can-still-be-discarded) caught a further case. Access could disappear and return while the same open was in flight. A caller now checks that its original grant of access is still valid.

[WhereModel](../../Where/WhereUI/Sources/Model/WhereModel.swift) stops recording before waiting for launch and scope cleanup. Review caught a missing step during ordinary logout, which now also shuts down the recording controller permanently. Lockout preserves history, consent and queued locations. A failed or canceled open can be retried once the previous owner finishes.

The [monitor](../../Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift) also tracks the task asking LifecycleKit to tear down and relaunch. That task can still be waiting after the replacement starts. On a second withdrawal the monitor cancels the old request and starts another. Cancellation checks prevent an obsolete request from shutting down the wrong replacement. The repeated-lockout test holds recovery open, checks that GPS stops while it waits and then verifies that Where releases the replacement store.

### What does shutdown guarantee?

A location source can resume after `stop()`. The [recording controller](../../Where/WhereCore/Tests/DeviceRecordingControllerTests.swift) and [location ingestor](../../Where/WhereCore/Tests/LocationIngestorTests.swift) also need a way to retire permanently. A [shutdown owner](../../Where/WhereCore/Sources/WhereShutdownable.swift) cancels its background tasks, waits for them and never restarts them. Calling shutdown twice is safe. [A reconciliation test](../../Where/WhereCore/Tests/RemoteDataChangeReconcilerTests.swift) holds work after it observes cancellation and checks that shutdown still waits.

[WhereServices](../../Where/WhereCore/Sources/WhereServices.swift) now retains the live region observer explicitly when it creates one. Reading immutable region geometry alone gives a caller no responsibility for stopping that observer. The old code tried to infer ownership by casting the reader.

Review found another task that could retain a scope after logout. [WhereScope](../../Where/WhereUI/Sources/Model/WhereScope.swift) now owns and waits for the log store to open. [The demo regression](../../Where/WhereUI/Tests/DemoModeTests.swift) deliberately delays the log and checks that replacement waits.

The first onboarding cancellation test established cancellation and preservation of installation state. Seeing retirement begin could not establish that it waited for onboarding to finish, so the team narrowed the test name.

### What changed on the lockout screen?

[The first layout revision](https://github.com/kyleve/Stuff/commit/f10214601223487ec0860659cecfddbbd3dd275b) removed the geometry measurement and custom padding. The shared `whereScreenRoot()` supplies width and spacing. Short messages center in the available space. Longer messages can scroll from the top, with bounce based on content size.

The same revision expanded the push registration conditional and explained two choices in the runtime. Compatibility uses SwiftData’s CloudKit container. Signing entitlements select Development or Production. Registering for silent updates does not ask for permission to show notifications.

## Execution record / resume point

These results come from the November 17 review of [PR #495](https://github.com/kyleve/Stuff/pull/495). The [original record](https://github.com/kyleve/Stuff/blob/e7f6b738b03000bbdce0b38473bdf13a990708da/Plans/2026-11-17-compatibility-review/01-ownership.md) preserves the snapshot commands. Independent reviewers checked the changes and their callers after fixes.

| Reviewed change | Recorded result |
| --- | --- |
| [Shutdown `9646b7a37`](https://github.com/kyleve/Stuff/commit/9646b7a374724755d6ed4ca996bdda00da331c4f) | 127 selected Core tests passed, followed by 11 sample correction tests. Both runs passed 30 architecture tests and the backup upgrader guard. Review corrected public protocol visibility and a second fixture that needed explicit observer ownership. |
| [Startup `b61b7c27b`](https://github.com/kyleve/Stuff/commit/b61b7c27b67b3d2193a31aa306892ff3eca28c43) | `./test --all --no-generate` passed 2,973 iOS tests, 28 host macro tests, 30 architecture tests and host helpers. The rebuilt compatibility suite passed 13 tests after the onboarding addition. |
| Construction and lint | `./test --architecture-only` checked the new location constructor owner and rejected the former owner in a fixture. SwiftFormat, SF Symbols and whitespace checks passed. |
| [Layout `f10214601`](https://github.com/kyleve/Stuff/commit/f10214601223487ec0860659cecfddbbd3dd275b) | All 15 root and onboarding references stayed unchanged. The final lockout run passed 16 references from 32 captures. The three suites covered 31 references and 47 captures in total. |

Reviewers inspected six changed images before recording just those failures. The recording-device and verification screens changed in light and dark appearances. Update Required changed on iPhone and iPad at the largest accessibility text size (AX5).

### What the models checked

With the pinned Java runtime, `./tla-check CompatibilityLockout CompatibilityPublication` matched all **40** expected outcomes, including counterexamples for deliberately broken variants. These are the November 17 results under `.build/tla/runs/`. The counts cover the ten configurations of the intended design. Searches that stopped at an expected counterexample are excluded.

| Model and recorded bounds | Run | Generated states | Distinct states |
| --- | --- | ---: | ---: |
| [Lockout](https://github.com/kyleve/Stuff/blob/b61b7c27b67b3d2193a31aa306892ff3eca28c43/Where/Specifications/CompatibilityLockout/README.md#recorded-run) | `CompatibilityLockout.xtNkQp` | 834,317 | 340,775 |
| [Publication](https://github.com/kyleve/Stuff/blob/b61b7c27b67b3d2193a31aa306892ff3eca28c43/Where/Specifications/CompatibilityPublication/README.md#recorded-run) | `CompatibilityPublication.qEL0mD` | 2,833,223 | 1,092,042 |
| Total | | 3,667,540 | 1,432,817 |

Independent review checked that the lockout model’s counter could stand for comparing opening identities in Swift. The model does not explore each retrying caller’s timing. The publication model keeps recorder eligibility fixed during a run. Neither result establishes what happens on two physical devices.

### Publication and later changes

The team replied to eight human threads after shutdown and startup, then three after layout. It verified one marked reply per thread and left resolution to the reviewer. It refreshed the PR description and the lockout, onboarding and root screenshot comments. All four published PNGs matched the inspected files. With browser access disabled, the team checked GitHub’s image markup through the API. Static captures cannot establish live scrolling or VoiceOver behavior.

The first round ended there. Before merge, the [next review](../2026-11-17-compatibility-access/README.md) tied opens to a specific grant of access, unified local and cloud verification, and put one lockout at the root. It renamed startup cleanup from `release()` to `shutdown()` and expanded the two models to 53 outcomes.

By `e7f6b738b`, the [screen](../../Where/WhereUI/Sources/Compatibility/DataCompatibilityView.swift) also offered App Updates and an optional explanation. The [onboarding redesign](https://github.com/kyleve/Stuff/pull/418) added cancellation checks around demo logout and guarded against onboarding waiting for a retirement that was itself waiting for onboarding. The compatibility suite now exercises both cases. The [launch](../../Where/WhereUI/Tests/WhereLaunchTests.swift), [reset](../../Where/WhereUI/Tests/WhereResetTests.swift), [onboarding](../../Where/WhereUI/Tests/OnboardingFlowModelTests.swift) and [coordinator](../../Where/WhereCore/Tests/DataCompatibilityCoordinatorTests.swift) suites cover the surrounding flows.

No implementation or reply remains in this plan. The December documentation review inspected source and historical results without rerunning them. Two-device propagation, offline account lookup on cold launch, Siri and share interaction, and Production deployment belong to the [release checks](../../Where/Where/README.md#cloudkit-rollout-and-device-validation).
