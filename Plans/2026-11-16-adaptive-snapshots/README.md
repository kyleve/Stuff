# Adaptive snapshot performance

A MainTabs snapshot can show the right data while the tab bar still has the wrong appearance. UIKit adjusts the glass to the content behind it a little later. Once the fixture could tell the renderer when the data and artwork were ready, we could ask how much of the old 1.5-second wait the glass still needed.

[PR #514](https://github.com/kyleve/Stuff/pull/514) lowered the minimum to **0.5 seconds** for the adaptive layouts. The complete MainTabs comparison saved **39.721 seconds (23.94%)** on a repeat run. Waiting just 0.25 seconds let more pixels change and made the comparisons slower. We also measured the cost of building the demo data and left that code alone in this PR.

## Planning checkpoint

Both experiments are complete. The user requested a further snapshot speed improvement after [the measurement series](../2026-11-16-snapshot-measurement/README.md). The change merged on November 17, 2026, as [`7908ae719`](https://github.com/kyleve/Stuff/commit/7908ae719494d0f29ff614c6b415284b34855724). Both manual CI runs succeeded. No step remains here.

The December 2 documentation review compared the merged diff with the capture paths and references at `e7f6b738b`. The measurements below are from November. [Later work](#what-still-applies) changed which cases run and how they get their data. [STU-121](https://linear.app/kve/issue/STU-121) tracks the broader investigation.

## Context and evidence

In the previous full run, 76 tests took 957.697 seconds. The 938 captures accounted for 886.837 seconds. MainTabs alone took 154.924 seconds for 61 images. The 39 adaptive images accounted for 121.406 seconds, including 65.819 seconds waiting for the view to settle and 46.025 seconds preparing it.

Those two costs suggested different experiments. We ran them serially on the same iPhone 17 simulator, using iOS 27.2, Xcode 27.2 (27B52) and an M5 Pro. Both used a new MainTabs baseline with review diagnostics enabled. The full run omitted those diagnostics, so its totals cannot tell us how much the change saved.

## Execution order and design

1. [Remeasure the minimum wait](01-adaptive-floor.md). Keep the native scene and pixel checks, try shorter waits, then repeat the best candidate without profiling code.
2. [Find the preparation cost](02-preparation-costs.md). Time the work inside that same baseline, then build five worlds without a mounted scene to see whether two callers were wasting time.

## Outcome

Each total adds up capture times and excludes the build and simulator startup. All three runs below passed the original references with zero retries.

| Work timed | 1.5 s baseline | 0.5 s trial | 0.5 s clean repeat |
| --- | ---: | ---: | ---: |
| All 61 MainTabs captures | 165.948 s | 125.385 s | 126.227 s |
| 39 adaptive captures | 130.733 s | 89.960 s | 91.037 s |
| Settling within those 39 | 65.605 s | 25.352 s | 25.424 s |

The other 22 captures took almost exactly the same time before and after. Nearly all the saving came from settling. The [second experiment](02-preparation-costs.md) found that building a fresh demo world still took about a second even with only one caller.

## What still applies

At `e7f6b738b`, [MainTabs](../../Where/WhereUI/Sources/MainTabs.swift) still waits at least half a second for adaptive images. The [reference directory](../../Where/WhereUI/SnapshotTests/__Snapshots__/MainTabsSnapshotTests/) holds 59 MainTabs images, 37 of them adaptive. [PR #521](https://github.com/kyleve/Stuff/pull/521) removed three adaptive right-to-left variants. [PR #588](https://github.com/kyleve/Stuff/pull/588) added the outer portrait view with a location selected.

Preparation changed separately. The [artwork series](../2026-11-17-snapshot-artwork/README.md) shared outline paths. The [shared world series](../2026-11-17-shared-snapshot-world/README.md) let the image tests reuse one demo world for compatible cases. At the reviewed revision that covers 34 of the 37 adaptive images. The three narrow windows still use fresh worlds to preserve tab layout. Remeasure with the current suite before using the November savings to predict another change.

## Outcome and requirements

**US-01.** Maintainers wanted faster feedback while checking the same images for the same mistakes.

| ID | What this experiment had to preserve or demonstrate | Plan |
| --- | --- | --- |
| R-01 | Measure where time goes and test a faster capture policy. | 01, 02 |
| R-02 | Keep image identities, sizes, references, tolerances, native controls and both accessibility passes. | 01, 02 |
| R-03 | Keep fixtures independent, await readiness, preserve cancellation and cleanup, and keep the formula for timeouts. | 01, 02 |
| R-04 | Publish reproducible evidence and verified changes above [PR #512](https://github.com/kyleve/Stuff/pull/512). | 01, 02 |

- **X-01.** No recording new references, dropping cases, weakening pixel checks or sharing mutable fixtures globally in this experiment.
- **X-02.** Calendar and WebKit changes belonged elsewhere.
- **X-03.** Production behavior could stay as it was. Any preparation change had to preserve the demo data and preview behavior.

## Questions and resolutions

All three questions closed during the November 17 experiments and review. Q-01 and Q-02 tested whether we could save time while preserving coverage and fixture behavior (R-01–R-03). Q-03 clarified the timeout requirement in R-03.

| ID | Question | What settled it |
| --- | --- | --- |
| Q-01 | How early can we capture native glass? | [Two 0.5-second runs](01-adaptive-floor.md) passed. At 0.25 seconds, 13 images gained larger differences. |
| Q-02 | Can we recover much time by removing a second caller? | [Isolated preparation](02-preparation-costs.md) still spent most of its time building the world. We kept both callers. |
| Q-03 | Does the timeout stay the same? | [Review caught the shorter ceiling](01-adaptive-floor.md#review-correction-derived-timeout). We accepted it and checked the selected policy in CI. |

## Plan review

The November 17 review used parent revision `bbbff2a43`. It checked which cases would change, why the native controls needed time, how the mounted scene and test both prepared the fixture, and how to restore the previous duration if neither candidate passed. Independent review then checked the full diff, timing logs, pixel diagnostics, parent CI and the book image. It identified the timeout correction above. No other source finding remained.

## Review and delivery

The branch `perf/adaptive-snapshot-readiness` followed `perf/snapshot-measurement` in [stack #513](https://github.com/kyleve/Stuff/stack/513). The clean repeat exercised the behavior in `1651e3df7`. The final edits documented the timeout and experiment results.

Because the only Swift change was a MainTabs duration and its comment, local image verification covered MainTabs. The full 938-image suite went to CI. [GitHub Actions](https://github.com/kyleve/Stuff/actions/runs/44023002277) and [CircleCI](https://app.circleci.com/workflow/b56d1e4a-3358-4d9a-8926-800bea3f32ef), including the [iOS snapshot job](https://app.circleci.com/workflow/b56d1e4a-3358-4d9a-8926-800bea3f32ef/job/38df45a4-b6f5-4d59-9e92-b2074f7b0451), succeeded on the published revision `c5cd82626`. That exercised the shorter timeout under the load of that run.
