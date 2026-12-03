# Snapshot dependencies and settling

A snapshot can look stable while SwiftUI is still loading rows. If the test measures too early, it can crop the last row even when every visible pixel looks right. On November 18 we asked whether newer snapshot libraries could tell us when the view was ready and spare us some of that waiting.

The upgrade fixed a different problem. On the 3,426-point Day Relabel screen, the accessibility image piled numbered highlights into one corner. The new renderer put them back on the controls. That correction and an approved redesign of the annotations justified the upgrade. We found no evidence of faster settling.

## Checkpoint

The user requested the experiment and approved publishing both package updates together against `main`. Both steps are complete in [PR 539](https://github.com/kyleve/Stuff/pull/539), merged as `e19c63f77`. Further performance work belongs to [STU-121](https://linear.app/kve/issue/STU-121).

| Step | What it established |
| --- | --- |
| [1. Test the dependencies](01-dependency-trial.md) | AccessibilitySnapshot 0.12.1 fixed the tall image while preserving the old badge style. That made a controlled timing comparison possible. |
| [2. Review the new annotations](02-annotation-refresh.md) | After the user approved the new style, we adopted 0.13.1 and refreshed 99 references. All 159 framework tests and 979 captures passed. |

At `e7f6b738b`, the [manifest](../../Package.swift) still requests swift-snapshot-testing from 1.19.7 and AccessibilitySnapshot from 0.13.1. The [lockfile](../../Package.resolved) resolves those exact versions. These libraries serve the test bundles. The upgrade made no change to the app's views or the local waiting policy.

## Scope and questions

**US-01.** A maintainer should be able to capture a view sooner and still trust its size and pixels.

**R-01.** Trace where each library participates in rendering, accessibility and readiness.

**R-02.** Check compatibility against approved images and measure whether the upgrade saves time. The trial used the per-call diagnostics from [PR 524](https://github.com/kyleve/Stuff/pull/524). The second step checked the images that the design change intentionally replaced.

**X-01.** Keep references, tolerances and settle policies fixed during every speed comparison. Recording the Day Relabel correction and approving the new style were separate decisions. The final suite run gives a baseline for later work.

**Q-01 (closed, R-01 and R-02).** Could either November 18 release tell us to capture earlier or reduce the wait in practice? Reviewing both libraries and our capture code found no new readiness signal. In the [four matched runs](01-dependency-trial.md#timing-result), both maintenance runs fell inside the range of the two controls. The new 0.13.1 style changed the comparison images, so those timings say nothing about its relative speed.

## Where the repeated waits went

The traces pointed back to our renderer. In local runs and a [CI sample](https://app.circleci.com/workflow/df6d565c-6c0f-450f-a067-ce45ea4fd1f5/job/e2998bf0-229f-4fe0-bb99-367433cb4bab) from [PR 530](https://github.com/kyleve/Stuff/pull/530), 148 captures waited once to measure the content and again to draw it at the final size. None needed accessibility parsing or a readiness hook. The first wait alone cost 43.6 seconds locally and 67.1 seconds summed across CI workers. Those figures put an upper bound on what skipping that wait could save in those runs.

The [geometry experiment](../2026-11-18-settlement-clocks/01-clock-and-readiness-trials.md#can-the-two-waits-be-combined) explains why. All 36 examples changed viewport or effective safe-area insets between stages. One delayed view measured 80 points before growing to 240. Reusing a view would still require checking its final layout.

[PR 541](https://github.com/kyleve/Stuff/pull/541) later adopted [single-mount capture](../2026-11-18-production-snapshot-capture/README.md) for 478 verified images. Eligible views can stay on screen between measurement and drawing. The [capture tests](../../Shared/SnapshotKitTesting/Tests/AsyncContentCaptureTests.swift) check which cases still need the ordinary path, including accessibility annotations and explicit minimum waits.
