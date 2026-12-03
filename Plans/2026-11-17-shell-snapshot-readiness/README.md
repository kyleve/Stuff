# Elsewhere and MainTabs snapshot readiness

A snapshot can stay perfectly still while the app is waiting for data. Elsewhere used to reach that point, load the outlines on its region cards, then wait for the pixels to stop changing again. MainTabs did something similar by starting a second report refresh after the first wait.

Both screens already knew which work could change the image. Moving that work ahead of the final pixel check saved **23.581 seconds across 79 captures** on the local debug simulator. The tests kept the same references and tolerances.

## Planning checkpoint

The owner asked for two experiments after the [Calendar investigation](../2026-11-17-snapshot-completion-hooks/README.md). Both are complete. [PR #520](https://github.com/kyleve/Stuff/pull/520) merged as `e74357058` on November 17, 2026. Nothing remains in this series. [STU-121](https://linear.app/kve/issue/STU-121) tracks the broader performance work.

The December 2 review checked the merged changes, current sources, tests and reference inventory at `e7f6b738b`. The timings below come from the November runs.

## Execution order

1. [Elsewhere artwork](01-elsewhere-artwork.md) could move first. The model already knew which regions to draw by the time the renderer measured the screen.
2. [MainTabs activation](02-main-tabs-activation.md) needed a way to tell which refresh finished. A retry can mount the same view value in a new controller while the report still contains the previous attempt's data.

The experiments were independent. Running them in that order gave each a separate measurement and commit.

## Outcome and constraints

**US-01.** A maintainer should be able to trust that the screenshot includes the work the screen started, without waiting twice for the same result.

| ID | What both experiments had to establish |
| --- | --- |
| R-01 | Keep the configurations, dimensions, references and tolerances. Still check that the final pixels settle and respect the measured minimum waits for native glass. |
| R-02 | Wait for work that belongs to this capture. In MainTabs that includes distinguishing a retry from moving the same controller between containers. Cancellation must release the wait. |
| R-03 | Compare like runs with `--timings --review --record never`. Keep a change only if the images pass and total capture time improves. Record unsuccessful results and remove failed prototypes. |
| X-01 | Leave global settling and production activation alone. Keep native effects enabled and avoid inspecting private runtime state. |

## Questions and evidence

All three questions closed on November 17.

**Q-01. Can Elsewhere load artwork earlier without changing the image?** Yes. The [focused run](01-elsewhere-artwork.md#execution-evidence) matched all 18 references exactly and saved 6.206 seconds. This resolved R-01 for plan 01.

**Q-02. How can MainTabs tell when the right activation finishes?** The mounted task now marks its own completion in debug fixtures. The [forced retry](02-main-tabs-activation.md#why-a-retry-needs-its-own-completion) held the next refresh open while the report still said it was loaded. Capture waited. That resolved R-02 for the 17 fixed-scene welcome and update cases.

**Q-03. How much time did the changes actually save?** The [combined run](02-main-tabs-activation.md#execution-evidence) fell from 113.220 to 89.639 seconds (20.8%). Elsewhere saved 6.200 seconds and MainTabs saved 17.381. Both met R-03. Some MainTabs pixels varied within tolerance. The comparison measures local capture work and cannot predict CI wall time.

## What still applies

Both fixtures still use `prepareForCapture` at `e7f6b738b`. That matters when reading about the later [single-mount optimization](https://github.com/kyleve/Stuff/pull/541). The [capture dispatcher](../../Shared/SnapshotKitTesting/Sources/CaptureConfiguredSnapshot.swift) excludes preparation hooks from immediate component capture. The [renderer](../../Shared/SnapshotKitTesting/Sources/SnapshotImageRendering.swift) also excludes them from direct reuse of the measurement wrapper. These fixtures still prepare their content and check the final pixels.

The reference count changed separately. [PR #521](https://github.com/kyleve/Stuff/pull/521) removed three adaptive right-to-left cases. [PR #588](https://github.com/kyleve/Stuff/pull/588) added a selected Locations case on the outer portrait display. At the review revision there are 18 Elsewhere and 59 MainTabs references, including the same 17 welcome and update cases. Use the original 18 and 61 when interpreting the timings.

## Plan review

The [original measurement notes](https://github.com/kyleve/Stuff/tree/e7f6b738b03000bbdce0b38473bdf13a990708da/Plans/2026-11-17-shell-snapshot-readiness) give the exact test selections for the baseline, image comparisons and retry checks.

At `49712814b`, source review established that Elsewhere could load its artwork without settled UI. MainTabs stayed an outline until review at `c4843ee05` established why a fixed scene and a separate completion for each mount were sufficient. The [Calendar change](https://github.com/kyleve/Stuff/pull/518) supplied the precedent for handling retries.

An independent reviewer checked the implementation, tests and raw comparisons, including cancellation, image metadata and minimum waits. The corrected Settings fixture and its separate passing run are recorded in [plan 02](02-main-tabs-activation.md#verification-history). No actionable finding remained.

After #518 merged at `161650d49`, synchronizing `perf/snapshot-shell-readiness` preserved each implementation tree. Elsewhere moved from `c4843ee05` to `ee4b36711` and MainTabs from `debf041d1` to `ff93236f1`. The final plan revision `b0dfa58cb` and merge `e74357058` also have identical trees. The tracked guidance check passed with an unrelated oversized local skill temporarily excluded and restored unchanged.
