# Faster snapshot reviews and smaller CI downloads

A small change to a label can make a large screenshot differ from its approved PNG. To explain the change, the review report used to calculate a color difference for every pixel, even on rows that were identical. CircleCI repeated a different kind of work. Each Mac downloaded the entire collection of approved images even though it ran only a fraction of the tests.

We could skip the unchanged rows and the unused downloads without asking the renderer to take a picture any earlier. That mattered because a screen can look stable while it is still loading.

## Outcome and delivery

Both changes shipped in [PR 535](https://github.com/kyleve/Stuff/pull/535) at `bb454d094`. [PR 530](https://github.com/kyleve/Stuff/pull/530) closed without a separate merge. The [original experiment record](https://github.com/kyleve/Stuff/blob/7580962fd4fd4030499904bab85d72e3a3a2bbd6/Plans/2026-11-18-snapshot-performance/README.md) describes that branch. The [extraction commit](https://github.com/kyleve/Stuff/commit/82b775cf7e051fb308087c06d78d4699556ab1f7) kept the row comparison, the download command, its use in CI and the regression tests.

| Independent change | What the November runs showed |
| --- | --- |
| [01 — Skip identical rows in the review report](01-review-diagnostics.md) | Both algorithms agreed on all 93 saved image pairs. A full local run with review enabled took 757.995 s, down from 805.560 s (5.90%). |
| [02 — Download each worker's own references](02-shard-references.md) | Four workers needed 75% fewer Git LFS object bytes with empty caches. The slowest download took 7.763 s, down from 28.529 s. |

The [whole CI job](02-shard-references.md#ci-verification) finished 72.885 seconds sooner. One worker in the first run also had a slow checkout and a timeout. The individual measurements above give a better sense of what each change saved.

These timings describe the original branch. It could compare one capture while rendering the next and recorded detailed traces of each wait. Neither feature came across in #535. At `e7f6b738b`, the [assertion](../../Shared/SnapshotKitTesting/Sources/AssertSnapshotReference.swift) finishes comparison before the next capture. CI also uses [three planned workers plus one for new suites](02-shard-references.md#outcome). Remeasure on that setup before estimating today's savings.

## Stories, requirements and exclusions

- **US-01 / R-01.** A developer wants to see how much of the image changed sooner. Plan 01 had to preserve the exact pixel count, largest RGB difference and rectangle measured from the top left. We measured both the calculation and representative tests.
- **US-02 / R-02.** A reviewer wants CI to spend less time downloading unused images. Plan 02 had to account for every assigned reference, including nested directories and new suites, and measure the reduction.
- **R-03.** Both changes had to keep the same tests, images, tolerances, verdicts, recording rules, retry policies and diagnostics. A missing or unreadable reference still had to be distinguishable from a match.

For these comparisons we held rendering, scheduling and fixture readiness fixed (X-01). We also kept the worker count, suite assignments and test selection fixed (X-02).

## Discovery and decisions

The starting point was a series of experiments. [#524](https://github.com/kyleve/Stuff/pull/524) traced waits, [#525](https://github.com/kyleve/Stuff/pull/525) removed some redundant waits and [#528](https://github.com/kyleve/Stuff/pull/528) tried overlapping comparisons with capture. The [earlier investigation](../2026-11-17-snapshot-settling-investigation/README.md) explains which fixture changes shipped.

[#529](https://github.com/kyleve/Stuff/pull/529) retained eager PNG processing, the comparison limit and the sampling cadence on that branch. Its [combined local measurement](https://github.com/kyleve/Stuff/blob/4f5b9d520b2f7be3e5c68cdfe23b964ab6b3d3c9/Plans/2026-11-17-snapshot-settling-investigation/11-combined-local-measurement.md) fell from 860.623 s to 805.560 s across 935 captures and 78 test functions with no retries. The separate #528 CI comparison went the other way, from 464.843 s to 484.093 s. We looked for costs we could isolate on each platform.

### Q-01. What could we skip locally without changing an assertion?

#### Can snapshot diagnostics skip identical pixel rows and still report the same differences?

Closed November 18 for plan 01. In the faster local run, 150 pairs had different PNG bytes. The report inspected 806,324,211 pixels, but only 20,799,209 differed in RGB. An earlier profile of 110 captures attributed 16.094 s to diagnostics. The original calculation could tell us exactly whether skipping identical rows preserved the answer.

The 727 ordinary captures without a reported difference also accumulated 25.772 s of comparison work, some of it already running in parallel. Bypassing the assertion for identical PNGs would need separate evidence about structural checks, sheet panels and recording precedence. [STU-124](https://linear.app/kve/issue/STU-124) records that earlier experiment and when to repeat it.

### Q-02. How could CI request less data and still check every image?

#### Can each CI worker fetch only the reference images for its assigned suites, including any newly added suites?

Closed November 18 for plan 02. Each worker fetched 877 files totaling 812.5 MiB by file size. Individual downloads took 19.3–54.6 s in the #528 runs. The suite inventory already knew where every test lived, so it could select the relevant directories even for newly added suites. [STU-146](https://linear.app/kve/issue/STU-146) covers the separate question of reusing cached objects.

### Why leave the waits alone?

The 24 installer captures spent 50.957 s in their measurement hook. Forty standalone Calendar month and badge captures spent 10.917 s waiting at the end without an observed change. Yet the screen that sets the initial position did change during its wait. Reusing a page or shortening a wait calls for evidence about the resulting image.

Later work [reused an installer web view](https://github.com/kyleve/Stuff/pull/559) and [verified 32 Calendar cases](../2026-11-18-settlement-clocks/README.md). A [separate sheet experiment](../2026-11-18-comparison-sheets/README.md) used the 757.995 s run as its starting point.

## Horizon and review

The November 18 review at `4f5b9d520` identified two traps. Alpha can change without affecting the RGB report, and an empty Git LFS filter can fetch everything. Both plans covered those cases and passed readiness review at `f6e69a177`. Reviewers checked the original diagrams as source.

The renderer and tooling investigators worked independently on `perf/snapshot-fresh-look`. The coordinator ran hosted tests serially. Independent review checked the diff through `99406503c`, repeated the measurement analysis, examined the saved image replay and checked all eight CI JUnit files. The review clarified the limits of zero-RGB reports and when CI falls back to a full download.

Both the [control workflow](https://app.circleci.com/workflow/2da703c7-3b59-44e8-a524-33c58bcb3a97) and [candidate workflow](https://app.circleci.com/workflow/df6d565c-6c0f-450f-a067-ce45ea4fd1f5) passed. The candidate `62984d360` differed from `99406503c` only in plan text. All six [GitHub checks](https://github.com/kyleve/Stuff/actions/runs/44308617386) passed on the candidate tree.

## Planning checkpoint

On November 18, 2026 the owner requested a fresh investigation, selection of improvements and implementation. Both independent plans are complete. The December 2 history check confirmed that both changes remain at `e7f6b738b`. No step remains in this series. [STU-121](https://linear.app/kve/issue/STU-121) covers the wider investigation.
