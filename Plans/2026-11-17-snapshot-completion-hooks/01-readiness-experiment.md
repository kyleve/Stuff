# Observe completion boundaries

Status: complete
Dependencies: none
Requirements: [US-01, R-01–R-03, X-01](README.md#outcome-and-constraints)

## Summary

Calendar snapshots could spend two waits checking pixels just to size and draw one screen.

1. **Measure Calendar once the mounted view has set up its months.** Each new attempt needs its own signal.
2. **Keep the final pixel check.** UIKit sent no callbacks in 188 waits without a scene, and one update cannot prove drawing is finished.

## What a completion signal needs to tell us

A screenshot of a scrolling calendar asks two questions. How tall should the image be? Are the pixels ready to draw? In November 2026 the renderer usually answered both by taking samples until they stopped changing. We tried to find a signal for each question and kept one change in [PR #518](https://github.com/kyleve/Stuff/pull/518).

## What UIKit could report

At `445375f86` we temporarily attached a `UIUpdateLink` to the view during each measurement or capture wait. It logged scene attachment, callback count, time to the first `.afterUpdateComplete` and total elapsed time under `UI_UPDATE_PROBE`. The observer requested no continuous updates and disabled itself on every exit. The usual pixel checks and timeouts still decided when to proceed.

Calendar and MainTabs exercised scrolling content, asynchronous loads, native bars and synthetic windows. All 124 captures passed on Xcode/iOS 27.2 with `--timings --review --record never`. A capture can wait more than once, so the table counts individual waits. Both time columns give medians.

| Window during the wait | Waits | Received a callback | First callback | Pixel check finished |
| --- | ---: | ---: | ---: | ---: |
| Detached from a scene | 188 | 0 | None | 331.58 ms |
| Attached to a scene | 33 | 33 | 6.47 ms | 570.15 ms |

The first 82 waits were all detached and silent. That ruled out a general replacement even before the run finished. The attached windows showed why the callback also needed a narrower interpretation. UIKit had finished one update. An asynchronous load or a native material could still change the image. The gap between the medians cannot tell us what changed or how much of the wait was necessary.

We removed the probe and kept the [negative result in the renderer guidance](../../Shared/SnapshotKitTesting/Guidance/experiments.md#public-ui-update-callbacks--2026-11-17).

## Why Calendar could measure earlier

The [mounted month task at the merge](https://github.com/kyleve/Stuff/blob/161650d49/Where/WhereUI/Sources/Primary/CalendarContentView.swift) sets the presentation's year, reconciles the available months and issues initial scroll commands without suspending. A fresh presentation starts with no year. By the time Swift Observation delivers the change, the task has issued those commands.

That was enough to start measuring this fixture. The renderer could still lay out the view repeatedly until its height stopped changing. Waiting until after sizing would risk capturing a short frame, even if every pixel in it had settled.

The November 17 review selected this one experiment. The image provider reused the existing declarations, with an independent wait for each configuration. After `onReadyToMeasure` returned, `measurementReadiness: .immediate` skipped pixel sampling during measurement. The final pixel check stayed in place. Ordinary previews, `HistoryColumn`, fixed frames and standalone synchronous fixtures kept their existing behavior. No shared renderer, production callback or public API change was needed.

## Why the first implementation passed and still failed review

Imagine a capture that times out after Calendar has set its year. [The capture runner](../../Shared/SnapshotKitTesting/Sources/CaptureConfiguredSnapshot.swift) can build a SwiftUI view value once and give that same value to a new controller on retry. The first version created its presentation when building the value. The second controller could therefore see the first controller's year and measure before its own months were ready.

All 63 images and three unit tests passed with that version. None of the images retried. Independent review found the stale state by tracing the controller lifetime, and we replaced the prototype.

### Reviewed correction: own readiness at mounting

The [debug wrapper](../../Where/WhereUI/Sources/Primary/CalendarSnapshotCases.swift) starts with empty SwiftUI state. When a controller mounts it, its task checks cancellation, creates a fresh presentation and stores the content built around it. Recomputing the body or moving the controller from measurement to capture keeps that content alive. A new controller starts empty, including on a retry or a new theme panel.

The diagram follows one successful attempt in **#518**, omitting cancellation and repeated layout passes. A retry starts again at the top with the same root view value.

```mermaid
flowchart TD
    A["Host mounts the Calendar wrapper"] --> B["Wrapper creates and registers a fresh presentation"]
    B --> C["Calendar sets its year and issues scroll commands"]
    B --> D["Measurement hook takes this registration once"]
    C --> E["Hook observes the year on this presentation"]
    D --> E
    E --> F["Renderer lays out and measures the full height"]
    F --> G["Renderer checks final pixels and draws"]
```

If mounting happens first, the hook takes the pending presentation. If the hook arrives first, it suspends until the mount supplies one. It checks that instance's year and waits for a change only if the year is still missing. The renderer limits the wait. Cancellation clears a pending waiter on the main actor so the next attempt can register normally.

## Validation and outcome

The corrected [unit suite](../../Where/WhereUI/Tests/CalendarSnapshotReadinessTests.swift) passed four tests across five cases. It covers both arrival orders, changes to an earlier presentation and cancellation before and after mounting.

Both [image suite tests](../../Where/WhereUI/SnapshotTests/CalendarContentViewSnapshotTests.swift) passed. The regression deliberately throws a timeout after the first hook completes. It checks that two controllers using the same root value received distinct presentations, that each had the expected year when measurement resumed and that the resulting image exceeded the 844-point viewport. The ordinary captures needed no retries.

### How much time the hook saved

The instrumented run spent 76.269 seconds on Calendar. To avoid charging the observer to the old behavior, we removed it and ran a separate control. The only temporary substitution made `calendarContent()` use the ordinary provider. We restored the tested source byte for byte afterward.

Both runs used the same timing, review and recording options. The table sums the same 63 captures on one local debug simulator. The hook ran in 50 of them. The candidate also ran the forced retry separately, so runner totals would compare different work.

| Work across 63 captures | Ordinary provider | Mounted hook | Change |
| --- | ---: | ---: | ---: |
| Measurement including the hook | 32.230 s | 10.345 s | 21.885 s faster (67.9%) |
| Final pixel checks | 21.419 s | 21.513 s | 0.094 s slower |
| All capture work | 75.626 s | 53.601 s | 22.025 s faster (29.1%) |

The hook itself took 2.270 seconds. The remaining measurement work took 8.075 seconds. Most of the total saving came from measurement, as intended. This was one comparison. It gives no estimate of CI wall time or of savings on the [later, smaller Calendar subjects](README.md#what-still-uses-the-calendar-hook).

### What the image comparison established

Capture identities, sizing, dimensions, 614,041,674 pixels and 99 tiles matched. We also checked the differences from the references, since a passing comparison can hide changes within tolerance.

Both runs reported 646 differing pixels in the light `MultiRegionPlannedStay` phone image and three in dark mode. The maximum channel difference was one level. The only extra diagnostic with the hook was for a theme sheet with zero differing pixels. The references and tolerances stayed unchanged.

We kept the corrected hook. Independent review checked both raw runs and the restored source. The shared renderer was unchanged, so the final comparison stayed focused on Calendar. The normal invocations also passed architecture, Flyover command, attribution and applicable host checks. Swift formatting, symbol lint and `git diff --check` passed.

## Reproducing the November comparison

These are the historical commands after `./ide --no-open` at the implementation revision `cde3fb37c`. The merged revision `161650d49` has the same source. To reproduce the control, change the provider in `calendarContent()` from `MeasuredCalendarSnapshots.self` to `CalendarContentView.self` before the second command and restore it afterward. Neither that substitution nor the UIKit observer shipped.

```sh
./test --only WhereUITests/CalendarSnapshotReadinessTests \
  --only WhereUISnapshotTests/CalendarContentViewSnapshotTests \
  --no-generate --timings --review --record never

./test --only 'WhereUISnapshotTests/CalendarContentViewSnapshotTests/calendarContent()' \
  --no-generate --timings --review --record never
```

The local archive includes the probe patch, callback observations, per-capture timings, comparison diagnostics and logs at `/Users/kve/.codex/visualizations/2026/11/17/01a1e71b-13f1-7c80-8aee-e46d45c92d5b/completion-hooks-results/`. The original working directories were `/private/tmp/stuff-completion-hooks-{probe,calendar-final,calendar-control}-20261117`.

[PR #518](https://github.com/kyleve/Stuff/pull/518) merged as `161650d49`. The local results above were the acceptance evidence. The [overview](README.md#what-still-uses-the-calendar-hook) tracks the later changes to capture timing. Nothing remains to resume in this step.
