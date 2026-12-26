# Wait for the report refresh that MainTabs already started

Status: complete

Dependencies: none. [Plan 01](01-elsewhere-artwork.md) ran first to keep its measurement separate.

Scope: [US-01, R-01–R-03 and X-01](README.md#outcome-and-constraints)

## Summary

A preloaded MainTabs report can look ready before the newly mounted screen has refreshed it.

1. **Wait for the refresh the screen already started.** The fixture avoids starting a competing refresh.
2. **Wait for each retry to finish its own refresh.** A previous attempt’s loaded state cannot satisfy the new check.

## How a loaded report can be stale

Imagine a welcome screen whose first capture times out. The renderer retries with the same SwiftUI view value in a new hosting controller. The report still says `.loaded`, even while the new screen is waiting for its first store read. A test that checks only that flag can take the picture too early.

Even the first attempt has this problem. The fixture starts with a loaded report to keep the calendar from moving during a loading transition.

Previously, the fixture waited for the screen to settle and then called `report.activate()` again. That gave the test a refresh it could await, at the cost of another refresh and another wait for stable pixels. Moving the second call earlier would introduce a race. Each call to [YearReportModel.activate()](../../Where/WhereUI/Sources/Model/YearReportModel.swift) starts a new lifecycle revision, so whichever call starts last can supersede the other.

## Why a retry needs its own completion

[MainTabs](../../Where/WhereUI/Sources/MainTabs.swift) already awaits activation when SwiftUI mounts it. In debug builds, the snapshot fixture can ask that task to register a small observable object called a `Mount`. The task sets its `didActivate` flag when activation returns, provided the task has not been cancelled.

SwiftUI stores the object in the mounted view's `@State`. Moving the same controller between containers keeps that state. A fresh controller starts with empty state and registers a new object, even if it received the same view value. A late completion from the first attempt can only change the first object's flag.

The diagram follows one successful capture. Other shell tasks are independent and omitted.

```mermaid
sequenceDiagram
    participant M as Mounted MainTabs task
    participant Y as Year report
    participant R as Snapshot readiness
    participant C as Renderer
    M->>R: Register this mount
    R-->>M: Return its completion object
    M->>Y: Start activation
    C->>R: Wait in prepareForCapture
    Y-->>M: Refresh returns
    M->>R: Mark complete if task was not cancelled
    R-->>C: Activation finished
    C->>C: Check pixel stability and capture
```

The hook and the task can arrive in either order. [MainTabsSnapshotReadiness](../../Where/WhereUI/Sources/Preview/MainTabsSnapshotReadiness.swift) keeps an early registration until the next hook consumes it. A hook that arrives first waits on a stream for registration. It then observes the flag, which also covers activation that already finished. Hooks run serially. Cancellation releases either wait and clears the registration waiter before the next attempt.

The [forced retry test](../../Where/WhereUI/SnapshotTests/MainTabsSnapshotTests.swift) makes the race repeatable. It forces a timeout after the first activation, then pauses the second activation inside a store read. The test checks that the report still says `.loaded` and the hook is still waiting. Releasing the read lets the hook finish.

## Where the signal is sufficient

Only the 17 welcome and update captures use this signal. Each keeps a fixed scene phase and does no writes or year changes. In a live scene, returning to the foreground can start another activation. Completion of the original task would say nothing about that later work. The change left production activation, foreground handling and the other snapshot families alone.

The hook runs in `prepareForCapture`. Native controls can still change after activation, so the renderer continues to check the pixels. At `e7f6b738b` the adaptive captures still allow at least 0.5 seconds for native glass, and the largest text welcome and update cases still allow at least 1 second. The [overview](README.md#what-still-applies) explains later changes to the image inventory and renderer.

## Execution evidence

The November 17 baseline attributed 8.567 seconds to the old MainTabs callback and the wait that followed it. That figure alone could not predict the saving because the new ordering also changed when the renderer began checking the pixels. The first trial took 74.452 seconds across 61 MainTabs captures, down from 91.329. The final comparison included Elsewhere as well.

| Local capture work | Baseline | Final | Saved |
| --- | ---: | ---: | ---: |
| Elsewhere, 18 images | 21.891 s | 15.691 s | 6.200 s (28.3%) |
| MainTabs, 61 images | 91.329 s | 73.948 s | 17.381 s (19.0%) |
| Both suites, 79 images | 113.220 s | 89.639 s | 23.581 s (20.8%) |

The 17 changed cases account for 16.875 seconds of the MainTabs saving. They fell from 30.018 to 13.143 seconds (56.2%). These are matched local debug-simulator runs with diagnostics enabled. The first trial supports the direction of the change, but the runs do not establish a distribution or predict CI wall time.

Both reference tests passed without retries. The runs used the same capture names, sizes, 390,611,286 pixels, 79 tiles and policies for measurement and settling. The renderer made 484 settling passes, down from 752. No reference changed.

Elsewhere matched exactly. MainTabs passed the existing tolerances with some pixel variation. The two existing differences at accessibility text size AX5 had identical diagnostics. The small difference in WelcomeLocations disappeared (345 pixels, at most two levels). Some unchanged adaptive cases varied slightly in the number and location of differing pixels.

## Verification history

The successful results came from separate invocations. All three commands below ran on November 17 with the same flags.

1. Five unit test functions passed. The [readiness suite](../../Where/WhereUI/Tests/MainTabsSnapshotReadinessTests.swift) covered five cases across three functions, including early and late completion, cancellation before and after registration, and rejection of a previous mount. Both existing [lifecycle tests](../../Where/WhereUI/Tests/MainTabsTests.swift) passed. The new snapshot test then failed to compile until the Testing SPI import was added.
2. Both reference tests passed and supplied the final comparison above. The retry fixture then crashed. Selecting Settings required a `WhereModel` in the environment, so the fixture was corrected to supply the same environment as the other hosted tests.
3. The corrected retry regression passed separately in 1.250 seconds. Only its fixture changed after the reference run. Neither earlier invocation passed as a whole.

```sh
TEST_WORKDIR=/private/tmp/stuff-shell-readiness-final-20261117 ./test \
  --only WhereUITests/MainTabsSnapshotReadinessTests \
  --only WhereUITests/MainTabsTests \
  --only WhereUISnapshotTests/MainTabsSnapshotTests \
  --only WhereUISnapshotTests/ElsewhereViewSnapshotTests \
  --no-generate --timings --review --record never

TEST_WORKDIR=/private/tmp/stuff-shell-readiness-final-images-20261117 ./test \
  --only WhereUISnapshotTests/MainTabsSnapshotTests \
  --only WhereUISnapshotTests/ElsewhereViewSnapshotTests \
  --no-generate --timings --review --record never

TEST_WORKDIR=/private/tmp/stuff-shell-readiness-retry-20261117 ./test \
  --only 'WhereUISnapshotTests/MainTabsSnapshotTests/retryWaitsForItsMountedActivationDespitePreloadedData()' \
  --no-generate --timings --review --record never
```

Architecture, applicable host checks, SwiftFormat, SF Symbol lint and whitespace checks passed. Independent review included the fixture correction. [PR #520](https://github.com/kyleve/Stuff/pull/520) merged as `e74357058`. The readiness helper and retry regression remain in the tree at `e7f6b738b`. No prototype instrumentation or implementation work remains.
