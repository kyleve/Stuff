# Compare settlement clocks and explicit readiness

Status: complete

This step covers [R-01 through R-03 and X-01](README.md) and depends on the [comparison sheet measurements](../2026-11-18-comparison-sheets/README.md). [PR 532](https://github.com/kyleve/Stuff/pull/532) records the trials. [PR 535](https://github.com/kyleve/Stuff/pull/535) merged the implementation.

## Summary

Waiting for layout and drawing took more than seven minutes across 935 local captures.

1. **Skip the final wait for 32 Calendar captures in the trial.** The focused suite saved about eight seconds.
2. **Keep the shared timing and sizing checks.** The broader trials did not establish that screens were ready earlier.

## How much time the two waits cost

A snapshot of a scrolling screen has to answer two questions. How tall should the image be? Once the view has that much room, has it finished drawing what we want to test? In the original renderer each question could cost several draws and at least 250 ms. Across 935 captures, waiting for views to settle took more than seven minutes locally.

We tried advancing the UI faster, checking size without drawing and skipping the final wait for components that already had their data. **Only the Calendar change shipped from these trials.** It removed 32 waits and saved about eight seconds in the focused suite.

## What a pass proves

The diagram follows an intrinsically sized view through the [baseline renderer](https://github.com/kyleve/Stuff/blob/956c210ee1ea360570a1d95927d7ff76f445ce85/Shared/SnapshotKitTesting/Sources/SnapshotImageRendering.swift). A host is the wrapper that puts the content controller on screen.

The renderer first asked how much space the content needed, including anything below the visible part of a scroll view. It then moved the same controller into a new wrapper at the chosen size. That move could trigger appearance callbacks or restart work.

```mermaid
flowchart TD
    Mount[Mount in the measurement wrapper] --> Ready[Run any measurement hook and apply the measurement wait]
    Ready --> Fit[Resize until the content fits]
    Fit --> Move[Move the controller into the final wrapper]
    Move --> Prepare[Prepare the view and apply the final wait]
    Prepare --> Finish[Handle any inset changes, actions or accessibility work]
    Finish --> Draw[Capture the image]
```

At either wait, a case could ask for immediate layout or for evidence that the pixels had stopped changing. Immediate layout yields to other tasks once, checks cancellation and lays out the view with implicit animations disabled. It suits a view whose inputs are already available.

For a sampled wait, the [settle loop](../../Shared/SnapshotKitTesting/Sources/SnapshotRenderingSupport.swift) suspends for 16 ms so other work can run on the main actor. It then lays out the view and draws the hierarchy with pending screen updates at 0.25 pixels per point. The draw itself averaged 55 ms locally and 112 ms in CI. The 16 ms sleep is only part of the interval between samples.

The [pixel check](../../Shared/SnapshotKitTesting/Sources/SnapshotPixelStability.swift) converts samples to premultiplied sRGB. Two more samples must match the first across at least 120 ms, allowing one unit per eight-bit channel. Comparing each sample with the first catches a slow fade that changes by just one level per frame. A larger change starts the interval over.

A sampled wait also has a minimum elapsed time, normally 250 ms. A case can raise it for a late update. Persistent motion can time out. A slow machine that has seen no change gets a bounded extension to collect enough samples.

Only 41 successful waits locally and 45 in CI observed any changed sample. It would be easy to conclude most waits were wasted. In one Root measurement, though, the samples met the quiet criterion at 607 ms and changed again at 1.031 s. Silence so far tells us little about work that has yet to start.

## Where the time goes

The [PR 531 baseline](../2026-11-18-comparison-sheets/01-sheet-composition.md) took 734.851 s locally. The CI column below adds work across four workers. A second saved on one worker can overlap a second spent on another, so those totals cannot predict when the job will finish.

| Work inside settlement | Local | CI, summed |
| --- | ---: | ---: |
| All calls, including immediate layout and retries | 443.204 s | 618.345 s |
| Drawing the hierarchy | 321.405 s | 501.976 s |
| Time actually asleep | 109.415 s | 98.711 s |
| Layout before sampling | 3.952 s | 5.753 s |
| Normalizing and comparing pixels | 1.596 s | 1.928 s |
| Number of samples | 5,829 | 4,495 |

Both runs completed 1,193 sampled waits and 625 immediate waits. CI also had one timeout. The successful sampled waits took 439.776 s locally and 605.667 worker-seconds in CI. Their minimum durations alone totaled **376.750 s**. Drawing and sleeping count toward that minimum. Even free samples could save at most 63.026 s locally and 228.917 worker-seconds in CI with the same minimums.

The [earlier profile and measurement trials](https://github.com/kyleve/Stuff/blob/f12cb58d8940a3e21b74e4d633a7bbe08044cb28/Plans/2026-11-17-snapshot-settling-investigation/03-controlled-experiments.md) illustrate the limit. Time Profiler attributed 1.740 of 3.793 sampled CPU seconds to color conversion. Wall-clock samples also caught waits on the render server. A cheaper bitmap format let the loop fit more samples into the same wait. A [trial that skipped some draws](https://github.com/kyleve/Stuff/blob/f12cb58d8940a3e21b74e4d633a7bbe08044cb28/Plans/2026-11-17-snapshot-settling-investigation/10-deadline-aware-sampling.md) also failed to save elapsed time consistently.

Grouping the same calls by purpose suggested a better question. Could we remove a whole wait?

| Why the renderer waited | Local | CI, summed |
| --- | ---: | ---: |
| Final content | 324.528 s | 452.453 s |
| Measurement | 82.027 s | 115.369 s |
| Native inset changes | 13.465 s | 15.181 s |
| Effects of an action | 14.136 s | 23.076 s |
| Accessibility preparation | 9.048 s | 12.266 s |

Of 808 measurement calls, 562 already used immediate layout. The other 246 captures sampled twice, once before sizing and again before the final draw. Those waits took 78.680 s and 82.991 s locally, respectively. In CI they took 109.492 and 113.283 worker-seconds.

## Which clocks can move

We tested one change at a time. A shared change needed to let delayed tasks and animations finish, preserve captures and save time repeatedly in real suites. The hosted trials used the pinned iPhone 17 simulator on iOS 27.2, ordinary references and recording disabled.

### A timer can fire while a Swift task is blocked

The synchronous [test helper](../../Shared/TestHostSupport/Sources/TestHostSupport.swift) `waitFor` runs the default run loop in 1 ms slices. Inside a main-actor job that can service a timer or commit a transaction while the queued task that loads the view is still waiting for its turn.

In six host probes an 80 ms pump delivered the timer every time. Both the dispatch callback and the actor task stayed queued until the caller suspended. On the simulator an 84 ms pump likewise fired the timer and left the actor task pending. The [SwiftUI regression test](../../Shared/SnapshotKitTesting/Tests/AsyncContentCaptureTests.swift) makes this visible. Its view stays red until a task turns it green.

The asynchronous helper `waitForAsync` releases the actor by sleeping 10 ms between checks. Its caller supplies a condition to test. The snapshot loop needs a draw each time to find out whether the picture has changed.

### Speeding up the layer only helped the animation

A separate window presentation helper sets `window.layer.speed = 100`. That advances animations in the [layer timing tree](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreAnimation_guide/AdvancedAnimationTricks/AdvancedAnimationTricks.html). A Swift task and the renderer's minimum and quiet intervals still measure elapsed time. The [snapshot host](../../Shared/SnapshotKitTesting/Sources/SnapshotHostingController.swift) already clears SwiftUI transaction animations. The renderer also disables UIView animations and suppresses implicit layout actions.

To check that the speed change actually worked, we paired a 600 ms explicit opacity animation with a task delayed by 160 ms. All four captures reached both green endpoints. The task woke after 164–167 ms at either speed.

| Window layer | Animation finished | Progress when the task woke |
| --- | ---: | ---: |
| 1× | 602 ms | About 27% |
| 100× | 20 ms | Fully opaque |

### Polling more often bought a small local gain

We ran Calendar, Settings and Root twice per policy with the same instrumented binary, fresh hosts and equivalent exports. Each run made 86 captures, recorded ten changed samples and passed the ordinary reference assertions. The command used `./test --no-generate --review --timings --record never`. Each pair below gives the first and second run.

| Sleep and layer speed | Swift Testing elapsed (s) | All waits (s) | Draws |
| --- | ---: | ---: | ---: |
| 16 ms, 1× (control) | 72.373 / 72.480 | 50.701 / 50.801 | 579 / 581 |
| 16 ms, 100× | 71.893 / 72.664 | 50.516 / 50.786 | 581 / 581 |
| 10 ms, 1× | 71.447 / 71.406 | 50.192 / 50.212 | 637 / 640 |

The faster layer helped once and lost time on repeat. The shorter sleep saved about one second out of 72.4 s locally (1.4%) at the cost of 10% more draws. Mean sleep time fell by 1.76 s while mean drawing time rose by 1.15 s. Calendar and Root improved, but Settings slowed slightly both times.

We kept the shared 16 ms sleep and ordinary layer speed. The shorter interval had no full-suite or CI evidence, and drawing already consumed about 502 worker-seconds on the loaded CI machines.

## Can the two waits be combined?

Suppose the image looks stable when we measure it. Could we trust it at capture time? We logged the initial, resized and final geometry for 38 Resolution, Root and Settings captures. Of the 36 that sampled at both stages, 22 changed viewport dimensions. All 14 that kept their dimensions changed effective safe-area insets when mounted again. None kept the same layout inputs throughout.

We also tried a narrower change. For measurement only, we polled the actual intrinsic size until it held steady for the usual quiet interval and the minimum time had elapsed. We still ran the ordinary final pixel check. This would save repeated draws if layout alone could tell us how tall to make the image.

### A green image can be too short

A test view painted progress every 40 ms. After 18 ticks it grew from 80 to 240 points and turned green. Ordinary pixel sampling saw the progress and waited long enough to measure 240 points. Height polling saw a steady 80 points and chose that height. Both final images were green. The second one lost two thirds of the view.

The real screens exposed the same risk. An [earlier trial](https://github.com/kyleve/Stuff/blob/f12cb58d8940a3e21b74e4d633a7bbe08044cb28/Plans/2026-11-17-snapshot-settling-investigation/03-controlled-experiments.md) had measured all 16 Settings images incorrectly when it skipped the wait. Even with 721 observations across the 36 measured cases, height polling accepted stable sizes and still clipped **every Settings image**. The default iPhone image cut off the last About row. Fifteen images lost 156 pixels (52 points) each. The AX5 large-text case lost 219 pixels (73 points). All 18 Resolution and four Root images matched exactly.

### What did drawing change?

Once height appeared stable and the minimum time had passed, we drew the low-resolution hierarchy once with `afterScreenUpdates: true`. We read the height again and required another quiet interval if it changed. All 16 Settings heights changed on the very first read after drawing.

To isolate elapsed time, we replaced each draw with an asynchronous sleep of that draw's measured duration. The 36 sleeps took 3.283 s against 3.161 s requested. Every export matched its counterpart from the trial without a draw, down to the clipped Settings images.

| Measurement policy | Time for 36 waits | Real images matching the ordinary capture | Height of the late-growing test view |
| --- | ---: | ---: | ---: |
| Ordinary pixel samples | 15.198 s | 38/38 (control) | 240 pt |
| Poll height only | 14.237 s | 22/38 | 80 pt |
| Poll height, draw once, recheck | 19.611 s | 38/38 | 80 pt |
| Substitute a matched sleep for that draw | Not recorded here | 22/38 | 80 pt |

Polling replaced 10.069 s of sample drawing with just 0.250 s of layout and size reads, yet the minimum waits left less than a second of savings. The single draw restored all 38 real PNGs byte for byte. Waiting until the minimum to draw and then checking height again cost an extra 4.413 s over the ordinary measurement.

On this runtime, drawing affected the state Settings used for sizing. The experiment could not identify a particular UIKit function or row responsible. It also showed why even a correctly timed draw might miss later content. Neither shortcut shipped.

One idea left with [STU-121](https://linear.app/kve/issue/STU-121) was to draw earlier and let the mounted content signal when work that can change its height has finished. Any such trial should compare both the chosen size and the final image, including the late-growing view. The [later single-mount design](#what-changed-afterward) addressed a different part of the cost by avoiding the move between wrappers.

## Which Calendar waits can be removed

A standalone month builds its grid synchronously from a loaded report. The badge example gets literal day values. Both already allowed immediate measurement. We tried `settle: .immediate` for the final draw too. The scrolling Calendar still had to run a task and find its initial position. Both scroll-position controls changed pixels during settlement.

Two ordinary Calendar runs took 38.909 s and 39.134 s. With immediate layout for all 40 standalone captures they took 28.156 s and 27.967 s. Every ordinary comparison passed.

We then compared identities, dimensions and full-resolution decoded RGBA pixels, including alpha. To catch a repeatable early frame, we also mounted fresh content, let it settle normally and waited an extra 500 ms before capture.

| Comparison | Exact matches | Largest channel difference |
| --- | ---: | ---: |
| Two ordinary runs across all three suites | 86/86 | 0 |
| Ordinary and delayed Calendar runs | 66/66 | 0 |
| Two Calendar runs with all 40 shortcuts enabled | 66/66 | 0 |
| Those 40 standalone captures against either ordinary or delayed output | 32/40 | 1/255 |

Both immediate runs differed from the controls in the same eight images. In light and dark variants of `Itinerary`, `ItineraryOverlap`, `FocusedPlannedStay` and `MultiRegionPlannedStay`, a total of 718 pixels differed by one color level. Dimensions and alpha matched. Overlays placed every difference on a diagonal stroke or clipped edge in the last cell of a hatched planned stay.

We kept the ordinary policy for those four examples and as the default for new months. The 32 exact variants came from seven other month examples plus `FlightAndEvidenceBadges` and `MonthAccessibility`. The remaining 26 Calendar captures kept their existing behavior.

With only those 32 waits removed, all 66 exports matched the ordinary and independently delayed PNGs byte for byte. Calendar took **30.910 s**, saving **8.112 s (20.8%)** against the 39.022 s control mean. That is close to the 8.000 s in minimum waits alone (32 × 250 ms). Rebuilding without the probes gave 30.804 s. In the baseline full runs the same 32 final checks had cost 8.646 s locally and 11.496 worker-seconds in CI.

### Why Flyover still waits

Review caught a second caller. Flyover uses the ordinary Calendar registration and wraps its exports in a different container. The first version passed the shorter wait through to that container for both shared components. We had only compared the standalone images.

The [Calendar registrations](../../Where/WhereUI/Sources/Primary/CalendarContentView.swift) now pass immediate settling for those two components through `measuredSnapshots` only. [CalendarSnapshotCases](../../Where/WhereUI/Sources/Primary/CalendarSnapshotCases.swift) applies each month's choice only when showing the standalone grid. The [Flyover regression test](../../Where/WhereUI/Tests/WhereFlyoverDataTests.swift) reads the actual export policies for both shared components. They allow immediate measurement and still request a settled final capture.

## Verification

These are the original branch results, measured against [PR 531](https://github.com/kyleve/Stuff/pull/531) at `956c210ee`. The 16 expected failures in each of the height-only and matched-sleep trials confirmed the clipping. The final implementation removed the probes and switches. It left the shared testing framework byte-identical to the baseline and changed no reference images.

The following focused run passed with the implementation in place. It exercised 66 Calendar captures, the Calendar retry case and three async-content tests.

```sh
./test --no-generate --timings --review --record never \
  --only WhereUISnapshotTests/CalendarContentViewSnapshotTests \
  --only SnapshotKitTestingTests/AsyncContentCaptureTests
```

All three `WhereUITests/WhereFlyoverDataTests` also passed. The root command's architecture and host checks, repository SwiftFormat lint and `git diff --check` passed.

### Full-suite results

| Elapsed time | [PR 531 baseline](https://app.circleci.com/workflow/3d287a3e-6209-463a-b589-f15dbd3ffcbc/job/00ea1ff5-8169-43b1-8e5f-24074338a7cb) | [PR 532 candidate](https://app.circleci.com/workflow/c6b2e8ee-8cb7-46bf-b341-ffdb890c4a68/job/3d10287a-960e-4ff6-aeaf-59ddcbf7dcb9) |
| --- | ---: | ---: |
| Local snapshot suite | 734.851 s | 727.801 s |
| Local settlement across the suite | 443.204 s | 435.988 s |
| Local Calendar within that run | 38.027 s | 29.683 s |
| CI snapshot job | 412.730 s | 406.673 s |
| CI Calendar on the same shard | 76.679 s | 60.596 s |

The runs covered the same 935 captures, 71 suites, 78 test functions, 1,014 tiles and 4,797,647,739 captured pixels. Exactly 32 sampled waits became immediate. Neither local run retried. The candidate had no CI settlement timeouts, and both initial-position controls still saw changing pixels.

Calendar finished 21.0% sooner on that CI shard. The 32 changed cases went from 11.496 s of final checks to 0.231 s of yielding and layout. That accounts for **11.265 worker-seconds and 124 draws**. The unchanged 34 captures also took 3.978 s less in summed capture work. Machine variation contributed to the overall 16.083 s difference. The focused local runs give the cleaner estimate.

The [original verification record](https://github.com/kyleve/Stuff/blob/f12cb58d8940a3e21b74e4d633a7bbe08044cb28/Plans/2026-11-18-settlement-clocks/01-clock-and-readiness-trials.md#full-suite-results) reports that the iOS build, unit tests, audience builds, snapshot job and GitHub checks passed at `61a6df387` on the trial branch. See the [CircleCI workflow](https://app.circleci.com/workflow/c6b2e8ee-8cb7-46bf-b341-ffdb890c4a68) and [GitHub Actions run](https://github.com/kyleve/Stuff/actions/runs/44329863542).

## What changed afterward

[PR 532](https://github.com/kyleve/Stuff/pull/532) closed without a separate merge. The Calendar source and test patch from [`0484d0016`](https://github.com/kyleve/Stuff/commit/0484d001617be4c6d079881f8a51ad938d49b24f) landed unchanged as [`ebe8901f2`](https://github.com/kyleve/Stuff/commit/ebe8901f257e87252df314e06a5e880ea7e458bf) through [PR 535](https://github.com/kyleve/Stuff/pull/535). That PR combined several improvements. The timing pairs above compare the two trial branches.

[PR 541](https://github.com/kyleve/Stuff/pull/541) subsequently let verified cases measure and draw on the same mount. At `e7f6b738b`, the [Calendar assertion](../../Where/WhereUI/SnapshotTests/CalendarContentViewSnapshotTests.swift) still uses the fixture's settle choice. It requests `.immediateComponent` for immediate cases and `.afterMeasurement` for the others. A request alone does not determine which waits run.

- The [renderer](../../Shared/SnapshotKitTesting/Sources/CaptureConfiguredSnapshot.swift) excludes annotated images from direct component capture. Four of the original 32 immediate variants carry accessibility annotations and use the general renderer. That explains the **28** direct Calendar captures in the [rollout results](../2026-11-18-production-snapshot-capture/01-adopt-and-verify.md).
- The [measured path](../../Shared/SnapshotKitTesting/Sources/SnapshotImageRendering.swift) can keep an eligible wrapper on screen and draw after layout, with checks for inset changes. The eight hatched variants kept their `.settled` declarations and qualified for this separately verified path. Their declaration alone no longer implies a second sampled wait.

When changing a fixture, check the container and the actual capture path before relying on these results. A new async load, scroll adjustment or annotation can change which pixels are ready when layout returns. Compare with a delayed capture and check the full height, especially the last row.
