# 03 — Which waits can we remove safely?

- Status: complete
- Depends on [02 — Classify costs](https://github.com/kyleve/Stuff/blob/0c70aabfaffee08342c96deeec04d48b486fbe9a/Plans/2026-11-17-snapshot-settling-investigation/02-classify-costs.md), completed at `2fd1cdfaa`.
- Answers Q-04 for [R-03, R-04 and exclusions X-02 through X-04](README.md).

## Summary

A screen with all its data loaded can still report the wrong height when measured immediately.

1. **Identify five providers that match deliberately delayed captures.** Settings still waits because early sizing cropped the bottom.
2. **Keep the shared renderer unchanged.** Neither trial showed enough benefit to change how all suites sample pixels.

## How much content Settings lost

Settings looked like a good candidate for immediate measurement. Its models were ready before the list appeared. Yet when we asked for its height immediately, 15 images lost 156 pixels (52 points) each. The largest accessibility text size, AX5, lost 219 pixels (73 points). A fixture can supply all its data while the hosted view is still working out how much space it needs.

Five other providers passed the same test, including comparisons with images taken deliberately late. [Plan 04](04-validated-improvements.md) delivered those changes. We also tried making every sample cheaper to draw. Neither renderer change earned its place in the shared loop.

## Why try these two changes?

In plan 02, 308 calls waited for pixels before measuring a view that would wait again for its final image. The measurement waits cost 95.652 seconds locally and 118.493 seconds on CI. Across all stages, drawing samples accounted for 72.9% of local settling time and 79.8% on CI. The two opportunities overlap because measurement itself draws samples.

A tempting shortcut was to stop as soon as the pixels first looked quiet. Seven local calls changed after reaching that point, spanning MainTabs, PlanningRegionPicker, Root and Flyover. Two Root measurements did the same on CI. We left those cases alone and looked for fixtures whose source explained why their size would already be correct.

## How we compared earlier captures

The ordinary path hosts a probe, resolves the size, then hosts the final capture. Preparation can run before the first wait for final pixels. Changes to insets, a later action or accessibility preparation can require further work before the image assertion. Setting `measurementReadiness: .immediate` skips sampling at the probe. It still lets size resolution converge and leaves the final wait in place.

We ran serially on the repository's iPhone 17 simulator with iOS 27.2 and Xcode 27.2 (27B52). Each invocation started its own process and controllers. Drawing a control frame on the candidate's host could flush pending updates and mask an early capture.

For a change that might capture earlier, we required an explanation from the fixture's lifecycle. We then checked it in three steps.

1. Alternate the ordinary and proposed policies twice each. This gives a sense of timing variation and catches changes between ordinary captures.
2. On another fresh host, add 500 ms before measurement settling and another 500 ms before final capture. If content arrives late, this run has a better chance of seeing it. Exclude the extra waits from savings.
3. Check dimensions, normalized pixels and existing references. Inspect any difference against repeated controls, including native drawing noise. Reject unexplained changes. For onboarding, start with a cold artwork cache and inspect the rendered cards.

The experiments used temporary adapters on `2fd1cdfaa` to select policies and export images. Focused runs used `./test --snapshots --record never --review --timings --only Bundle/Suite` with the actual bundle and suite substituted. Each run recorded the command, environment, source hashes and exit status. The delays and exports existed only for the experiment.

## Measurement and preparation

The first trial included six providers. We kept every Settings variant because the width observer could affect gutters and wrapping. All 16 heights failed as described above. We did not isolate which component caused the missing height. We rejected the change for the whole provider and repeated the comparison on the remaining five alone.

A [later Settings experiment](../2026-11-18-settlement-clocks/01-clock-and-readiness-trials.md) narrowed the cause. One hierarchy draw corrected all 16 heights. Sleeping for the same time left them clipped, including the last About row on the default iPhone. Drawing can change the state that sizing reads. The same one-draw shortcut still missed a deliberately late update in another fixture.

Each row covers the same 62 captures. Times are seconds. The test phase includes work outside capture, and capture includes settling.

| Run | Test phase | Capture | Settling | Sample passes |
| --- | ---: | ---: | ---: | ---: |
| Ordinary 1 | 75.150 | 54.521 | 37.763 | 583 |
| Earlier 1 | 55.667 | 34.892 | 18.073 | 273 |
| Ordinary 2 | 75.762 | 54.662 | 37.330 | 569 |
| Earlier 2 | 56.017 | 36.415 | 18.606 | 269 |
| Deliberately delayed | 146.056 | 121.727 | 38.902 | 551 |

For all 62 captures we compared dimensions and pixels after normalizing to premultiplied sRGB. They matched exactly within each pair, between ordinary runs and between the second earlier run and the delayed run. The successful runs had complete traces and no retries.

Across the repeated pairs, mean capture work fell by **18.938 seconds (34.69%)**. The test phase fell by 19.614 seconds (25.99%) and settling fell by 19.207 seconds (51.16%). These are three ways of measuring the same change.

We accepted immediate measurement for UpdateBuild, UpdateHistory, FlightReviewPointRow, PrivacyPassportCard and OnboardingThemeSelection. This removed sampling from 62 measurement calls. The change also avoided ten extra waits after loading onboarding artwork.

### Why onboarding could load artwork earlier

The theme selection is supplied. Loading a California outline fills space already reserved by the card, even though different cards can have different heights. Previously the test waited for a settled image, loaded artwork and waited again. Moving the load to `prepareForCapture` lets the final wait cover the mounted cards publishing their artwork. A warm path cache alone cannot tell us that publication has happened.

In a separate pair, onboarding ran first in each new process. All ten images matched exactly. Visual inspection found the California artwork in both theme specimens. Capture work fell from 12.536 to 6.076 seconds. This pair checks the cold path independently of the 62-image timings.

## Rendering

The other question was whether every fixture could draw cheaper samples. We kept `afterScreenUpdates: true`. Apple's [hierarchy drawing documentation](https://developer.apple.com/documentation/uikit/uiview/drawhierarchy(in:afterscreenupdates:)) warns that otherwise a draw can miss recent changes. An old frame could make the loop declare success too soon.

A 20-second simulator Time Profiler trace of the focused workload recorded 22.344 seconds of CPU sample weight across threads. Of the 3.793 seconds in settle-image rendering, 1.740 fell under `CGColorTransformConvertUsingCMSConverter`. A separate ten-second wall-clock sample found color conversion in 669 of 1,164 rendering stacks and also saw render-server waits. The stacks suggested that conversion might happen before downsampling. They did not reveal buffer dimensions or establish CPU proportions for the whole suite.

We tried keeping extended color through downsampling, then normalizing the small result to sRGB as usual. Separately, Apple's [renderer documentation](https://developer.apple.com/documentation/uikit/uigraphicsrenderer) suggested a way to save context allocation. We reused one renderer within a wait while its bounds stayed the same. Both experiments kept every required draw, deadline, pixel tolerance and final image path. We timed them without the profiler.

Each row covers 110 captures. Times are seconds.

| Run | Test phase | Capture | Settling | Drawing | Sample passes |
| --- | ---: | ---: | ---: | ---: | ---: |
| Ordinary 1 | 133.108 | 113.834 | 64.770 | 48.468 | 810 |
| Extended color 1 | 133.101 | 112.027 | 62.991 | 42.319 | 1,019 |
| Reuse | 134.216 | 112.740 | 64.096 | 48.045 | 799 |
| Ordinary 2 | 134.979 | 113.315 | 64.463 | 48.295 | 799 |
| Extended color 2 | 138.731 | 117.884 | 62.383 | 42.302 | 975 |

Extended color saved a mean 6.071 seconds of drawing (12.55%). Faster draws let the loop fit **more samples** into the unchanged minimum wait. Settling saved only 1.930 seconds (2.99%) and the test phase took 1.873 seconds longer on average. We dropped this change. CI draws were slower to begin with, so this local trial leaves the CI effect unknown.

The reuse pilot fell within the variation between controls. We stopped there, before a second run or the changing-bounds and fresh-sample tests we would have required to retain the extra state. The pilot only rules out adopting this particular prototype on the available evidence.

### What the renderer tests protect

The two extended runs and repeated controls agreed on dimensions. No normalized channel differed by more than one unit. Diagnostic output confirmed 8-bit sRGB and 16-bit extended sRGB contexts. Both formats passed nine renderer test functions.

We kept [the UIKit hierarchy test](../../Shared/SnapshotKitTesting/Tests/SnapshotRenderingSupportTests.swift). Its six arguments exercise real compositing and downsampling, including wide color, transparency, cumulative fading, a single changed sample pixel at the bottom edge and fractional patches beside saturated color. Drawing directly into a scripted context could miss a change lost during that conversion. The [framework notes](../../Shared/SnapshotKitTesting/Guidance/experiments.md) explain why these cases matter even with the original renderer.

## Other repeated stages

Native inset reconciliation and accessibility preparation can change geometry or the state used to parse annotations. We found no reliable substitute for either step. The investigation also left several case-specific questions with [STU-121](https://linear.app/kve/issue/STU-121).

- Root's launcher and Device Layout's world preparation awaited a task owned elsewhere. Cancelling a waiter on `Task.value` leaves that work running. Moving these hooks into a bounded preparation group would require testing cancellation with the owner. Device Layout's preloaded test would also have to forward the hook.
- DevicesSettings can change height during session startup. A change there needs evidence for overlapping starts and cancellation.
- PlacesYear also loaded artwork. Its hook looked worth testing separately, but the onboarding comparison says nothing about its timing or geometry.

The [later sampling trial](https://github.com/kyleve/Stuff/blob/f12cb58d8940a3e21b74e4d633a7bbe08044cb28/Plans/2026-11-17-snapshot-settling-investigation/10-deadline-aware-sampling.md) saved draws without a repeatable elapsed gain. Any new trial needs to preserve current-frame drawing and the full quiet interval. Drawing less frequently can itself affect how the hosted UI progresses. The original study did not test either renderer candidate on CI.

## Evidence, cleanup, and review

The original review recorded local artifacts under the following directory outside Git. Availability depends on the machine.

```text
/Users/kve/.codex/visualizations/2026/11/17/01a1e71b-13f1-7c80-8aee-e46d45c92d5b/snapshot-settle-improvements-results/
```

- `attribution/` held the Instruments trace, CPU exports, wall-stack sample and focused test artifacts.
- `experiments/` held logs, result bundles, PNGs, commands, hashes, comparisons, timings, scripts and the final prototype patch.
- `experiments/excluded-runs.json` identified two failed adapter builds and a check against stale products. None contributed to passing counts or timings. Rebuilds passed for both formats.

Independent review corrected the async sizing assumptions, identified the Settings risk and required the real hierarchy and cold artwork checks. The final review recomputed traces and image inventories. It also confirmed byte equality for the 62 selected PNGs and ten cold onboarding PNGs in the checked pairs. Minimum waits, quiet intervals, budgets and retry behavior were unchanged.

The experiment restored the temporary renderer and capture adapters byte for byte. A clean rebuild passed all nine `SnapshotRenderingSupportTests` functions, including the six hierarchy arguments. SwiftFormat lint on that test file and `git diff --check` passed. The original guard output was under `/private/tmp/stuff-settle-final-guards/` with a sibling console log.

## Resume point

The experiment finished at `433450cba` on [#525](https://github.com/kyleve/Stuff/pull/525), above [#524](https://github.com/kyleve/Stuff/pull/524). Both closed. [#535](https://github.com/kyleve/Stuff/pull/535) retained the tests, findings and [plan 04's verified fixture changes](04-validated-improvements.md). That step checked the late-changing cases locally and on CI. No renderer prototype or experimental delay went to main.
