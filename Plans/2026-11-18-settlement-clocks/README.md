# When can a snapshot stop waiting?

In one experiment, the last About row disappeared from a Settings snapshot even though every visible pixel had stopped changing. The renderer measured the screen too soon, chose a height that cut off the row, and waited for the contents of that smaller rectangle to settle. A longer wait at the end would still leave the row outside the picture.

A standalone Calendar month has a different problem. The fixture supplies a loaded report, and the grid can lay out all its days immediately. Waiting another quarter of a second for every light, dark and accessibility variant adds up.

## Outcome

The [clock and readiness trials](01-clock-and-readiness-trials.md) found **32 Calendar captures** where removing that final wait preserved every pixel. The focused suite fell from **39.022 s to 30.910 s** (20.8%). On CI those 32 cases saved 11.265 seconds of waiting. The shared renderer kept its existing defaults.

## Requirements and review

**US-01.** A maintainer trying to shorten a snapshot run needs to know what work can still change the picture and how to tell when that work has finished.

The owner requested the investigation and authorized trying the alternatives. We reviewed the design against the [comparison sheet baseline](../2026-11-18-comparison-sheets/README.md) from [PR 531](https://github.com/kyleve/Stuff/pull/531) at `956c210ee`, the [earlier renderer trials](https://github.com/kyleve/Stuff/blob/f12cb58d8940a3e21b74e4d633a7bbe08044cb28/Plans/2026-11-17-snapshot-settling-investigation/README.md), timing traces and the fixture code.

An ordinary reference comparison allows small differences. For a fixture to skip its wait, we also required matching dimensions and exact decoded pixels against both the ordinary capture and a fresh view given extra time.

[Plan 01](01-clock-and-readiness-trials.md) covers the whole investigation.

| Scope | What we needed to establish |
| --- | --- |
| R-01 | Explain why measurement and final capture can each wait, how the renderer judges stability and how much time the minimum waits account for. |
| R-02 | Test scheduling and animation speed separately. Check that delayed tasks and animations finish and that a speedup repeats on real suites. |
| R-03 | Try removing waits where the fixture supplies everything synchronously. Check the images and repeat the timing comparison. |
| X-01 | Keep global minimum waits, comparison tolerances and reference images unchanged. |

## Which waits could we change?

### Q-01. Can we make the UI progress faster?

#### Can clock changes make scheduled tasks or animations finish sooner during snapshot capture?

Closed for R-01 and R-02. The scheduling probes showed that a timer can fire while a queued Swift task is still blocked. Speeding up the window layer advanced an explicit animation but left the task on its original schedule. In the [suite trials](01-clock-and-readiness-trials.md#which-clocks-can-move), polling more often saved just 1.4% locally and required 10% more draws.

### Q-02. Can one size check stand in for both waits?

#### Can the renderer use one stability check for both measurement and capture without cropping the view?

Closed for R-01 and R-03. Root could change after a quiet interval, and Settings could report the wrong height. We looked for cases where the view kept the same size and safe area across both mounts. None of the 36 measured examples did. The [height trials](01-clock-and-readiness-trials.md#can-the-two-waits-be-combined) also reproduced the missing About row. A later design kept eligible views mounted throughout capture.

### Q-03. Which Calendar cases can skip the final wait?

#### Which standalone Calendar snapshots can skip the final wait and still match both control captures pixel for pixel?

Closed November 18 for R-03. All 40 standalone variants passed their ordinary comparisons. Only 32 matched both controls exactly. The [pixel audit](01-clock-and-readiness-trials.md#which-calendar-waits-can-be-removed) explains why the eight images with diagonal planned-stay markings kept their original policy.

## Checkpoint

This experiment under [STU-121](https://linear.app/kve/issue/STU-121) is complete. The team ran the trials on `perf/snapshot-settlement-clocks`, corrected a shared Flyover export policy during independent review and verified the change locally and in CI.

[PR 532](https://github.com/kyleve/Stuff/pull/532) closed without merging separately. [PR 535](https://github.com/kyleve/Stuff/pull/535) landed the Calendar change and its regression test in [`ebe8901f2`](https://github.com/kyleve/Stuff/commit/ebe8901f257e87252df314e06a5e880ea7e458bf).

For the current choice of rendering path, see [what changed afterward](01-clock-and-readiness-trials.md#what-changed-afterward) and the [single-mount rollout](../2026-11-18-production-snapshot-capture/README.md). The timings here describe the earlier renderer.
