# Comparison sheet performance

A comparison sheet puts several snapshots under labels in one PNG. By the time the test arranges them on the page, every panel is already a finished image. Yet in five suites that produce only sheets, the tests spent about as long finishing the assertions as they spent capturing the panels.

We found two places to save time. SwiftUI could draw the grid as soon as it had laid out the labels and images. Once the renderer had encoded that grid, ImageIO could add the panel locations to the same PNG without compressing the pixels again.

## Outcome

The five suites took **25.7% less time locally** and **24.8% less time on CircleCI**. Replaying the same panels through both versions produced identical pixels, panel locations and verdicts on all 57 sheets. The full local snapshot run fell from 757.995 s to 734.851 s. On CI, the slowest worker in the first run had no sheets, so the suite timings give a better estimate of the benefit than the duration of the whole job.

[Plan 01](01-sheet-composition.md) records how we separated the two costs and caught a missing color-space tag in the first writer. Both changes landed in [PR 535](https://github.com/kyleve/Stuff/pull/535).

## Scope and decisions

**US-01.** A developer running component snapshots wants a verdict sooner after the last panel finishes. A small regression in one panel must still fail the test even when it occupies very little of the full page.

**Q-01 (closed, November 18, 2026). Where should we look first?** The [previous investigation](../2026-11-18-snapshot-performance/README.md) left about 42.0 s locally and 55.3 summed seconds in CI outside the panel timings in those five suites. Inspection at `7580962fd` showed an extra wait for the grid to stop changing and a second PNG encode. We chose to measure each separately across all six suites that produced sheets, including Calendar, which also captured ordinary images.

Plan review identified a risk in checking the images alone. Consider a long heading that wraps onto a second line. The panel below it can move even though its own pixels are unchanged. A future test will use the saved coordinates to crop that panel from the approved image. This is why we required measured positions at the simulator's display scale as well as an exact comparison of the entire page.

| Scope of plan 01 | What the experiment had to show |
| --- | --- |
| R-01 | Measure the work after panel capture and keep each change only if it saves time. |
| R-02 | Given the same panels, preserve every canvas pixel and the ordered map of panel identities, labels and bounds. Equivalent PNG encodings are acceptable. |
| R-03 | Keep both the individual panel checks and the whole-sheet verdict. Preserve recording behavior and capture counts. |
| X-01 | Leave public readiness policies, panel capture, tolerances, committed images and shard assignments alone. |

## Checkpoint

The owner selected this follow-up to [PR 530](https://github.com/kyleve/Stuff/pull/530). The sole [experiment is complete](01-sheet-composition.md#full-local-run-and-delivery). The original team ran local benchmarks on `perf/snapshot-comparison-sheets`, a second investigator replayed fixed inputs, and an independent review checked the results. [PR 531](https://github.com/kyleve/Stuff/pull/531) holds the trial. It closed without a separate merge.

At `e7f6b738b` both changes remain in use. No step remains in this series. [STU-121](https://linear.app/kve/issue/STU-121) covers broader snapshot performance. [STU-123](https://linear.app/kve/issue/STU-123) records the need to make these costs visible in routine reports.
