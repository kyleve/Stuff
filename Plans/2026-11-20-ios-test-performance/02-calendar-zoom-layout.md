# 02. Reduce layout work during Calendar zoom

Status: complete. [PR 548](https://github.com/kyleve/Stuff/pull/548) merged as `9dd17d9b5` ([STU-338](https://linear.app/kve/issue/STU-338)). The [original experiment](https://github.com/kyleve/Stuff/blob/53c2bdf40/Plans/2026-11-20-ios-test-performance/02-calendar-zoom-layout.md) was reviewed against `798c61cc4` on November 20. It was independent of [demo batching](01-demo-journal-batch.md).

## Summary

Calendar mounted the same month twice during one zoom, adding layout work to every transition.

1. **Keep the original month visible through measurement and animation.** The hosted suite saved about three seconds.
2. **Preserve position through repeated zooms and window resizing.** The test still covers both motion settings.

## Why keep the slow test?

[CalendarContentViewTests](../../Where/WhereUI/Tests/CalendarContentViewTests.swift) zooms in and out six times. Halfway through it resizes the same mounted view between 402 and 1,210 points. That catches a month losing its position when the available width changes. The test starts at each width with Reduce Motion both on and off, and also opens the estimate.

Faster zoom had to preserve selection, scroll alignment, geometry, motion and accessibility (US-02, R-02). Cutting cycles or shortening animations would weaken that evidence. X-02 also ruled out moving to lazy rows or accepting a visual change by recording new reference images.

## Why the first four attempts stayed out

A 42-second Time Profiler capture yielded 29.373 seconds of CPU sample weight. SwiftUI graph updates appeared in 61% of samples, layout sizing in 27% and test element lookup in 8%. Those groups overlap. Building stay indicators alone appeared in 2.384 seconds of samples, which made the day cells a reasonable place to start.

Each trial changed one thing. The columns show elapsed seconds for the full hosted suite and its zoom test without profiling.

| Trial | Suite | Zoom | What we learned |
| --- | ---: | ---: | --- |
| Original control | 75.575 | 56.407 | We repeated this baseline for the final comparison. |
| Draw the stay band in the cell's bounds | 87.773 | 68.306 | A concurrent build made timing hard to interpret. Strict image comparison caught a shifted hatch on planned stays. |
| Build day accessibility only for standalone cells | 76.038 | 56.975 | Whole months already had one summary. Skipping child work showed no saving here. |
| Give each week an eager stack of equal-width cells | 76.582 | 57.211 | The native grid was faster in these runs. |
| Give the native grid fixed-height tracks behind the cells | 78.287 | 58.703 | The extra sizing views showed no saving either. |

The drawing trial passed the hosted behavior checks. The image difference alone was enough to reject it. We kept the original band extension across half the gap, rounded ends, colors, contrast and hatch alignment, then looked at how often Calendar built a whole month.

## Retaining the source months

The overlay now keeps one identity for the transition and one tile per target. During measurement, the tile uses its source frame for both ends. When the destination arrives, SwiftUI updates the same tile and starts the existing animation. A destination can also be ready when the overlay first appears, so the animation checks on first appearance as well as on change.

The overlay still covers neighboring tiles during motion and leaves the actual scroll view in position. SwiftUI signals completion when it removes the animation. Reduce Motion bypasses this spatial overlay, so we expected the saving to be concentrated in the other two cases.

The change originally lived in `CalendarZoomOverlay.swift`. The extraction in `ace955853` kept the transition identity in [CalendarScrollView](../../Where/WhereUI/Sources/Primary/CalendarScrollView.swift), moved the phase handling to [CalendarZoomFlight](../../Where/WhereUI/Sources/Primary/CalendarZoomFlight.swift) and put the endpoint views in [CalendarFlyingTile](../../Where/WhereUI/Sources/Primary/CalendarFlyingTile.swift).

## Did the animation still run?

[CalendarZoomOverlayTests](../../Where/WhereUI/Tests/CalendarZoomOverlayTests.swift) counts mounts through completion for both arrival orders. On the old code a late destination mounted the source twice. With the fix, each endpoint mounted once. Independent review checked identity, cancellation, completion and this regression.

The mount test disables animation. A separate experiment ran a real spring and observed intermediate widths between 120 and 370 points. Both versions took about a second with either arrival order. Right-to-left layout and spoken VoiceOver behavior received source review only.

## Matched local results

The original ten tests ran twice per version on the same iPhone 17 simulator with iOS 27.2. The improvement came from spatial zoom. The Reduce Motion cases stayed close to the control.

| Elapsed time | Original runs | Retained months | Mean saving |
| --- | ---: | ---: | ---: |
| Ten hosted tests | 75.575, 75.513 s | 72.579, 72.304 s | 3.103 s (4.1%) |
| Zoom across four configurations | 56.407, 56.721 s | 54.213, 54.154 s | 2.381 s (4.2%) |

The new regression took 0.095 seconds, leaving about **3.0 seconds** of local savings including its cost.

The implementation was recorded at `09d395501`. All ten tests passed under `./test --only WhereUITests/CalendarContentViewTests`. Another 21 tests passed across `CalendarMonthAccessibilityTests`, `CalendarPresentationStateTests`, `CalendarZoomOverlayTests` and `CalendarZoomTransitionStateTests`.

Both tests in `WhereUISnapshotTests/CalendarContentViewSnapshotTests` passed with `--record never --review`. Of 66 images, 17 differed by at most one color-channel level, within the existing tolerance. No reference changed. Architecture and host checks, SwiftFormat lint and diff checks passed.
