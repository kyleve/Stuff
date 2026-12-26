# 01 — Build the demo world once for compatible images

- Status: complete
- Depends on: None. This step followed the measurements in [PR #516](https://github.com/kyleve/Stuff/pull/516).
- Covers [US-01, R-01–R-04 and X-01](README.md#outcome-and-constraints).

## Summary

Rebuilding the same travel history for every layout made two snapshot suites slow.

1. **Reuse demo data for 44 compatible images.** Each still has its own navigation and layout.
2. **Start fresh for three narrow windows.** Reuse shifted the tab bar about 33 pixels in those cases.

## What the first timing missed

The 39 adaptive MainTabs images and eight Device Layout Lab images each built the same demo world. Reusing it across all 47 looked promising from the timings alone. Capture time for the two suites fell from 153.241 to 108.089 seconds, but three images failed their reference checks.

## Why three windows still start fresh

All 70 captures in that first trial had the expected names and dimensions. In the narrow Locations, Year and Settings windows, however, the native tab bar appeared about 33 pixels too low. Year content moved too. The other reported differences above one color step matched the baseline.

We tried preparing the data before mounting the view. We also tried waiting 1.5 seconds in place of the usual half second. Both experiments reproduced the same failures. The narrow window simulates a compact iPad in a detached viewport. Regular-width phone captures retain a scene for native bar layout. Review found no existing signal that would tell us when the narrow layout was correct.

[MainTabs](../../Where/WhereUI/Sources/MainTabs.swift) therefore calls the original builder for each narrow case. We removed the probes, kept the 0.5-second minimum wait and left the renderer and references alone. Revisiting this choice would require showing that a preloaded world reproduces the tab and content positions under the original comparison settings.

## Design

The diagram shows the paths that shipped in November. It omits unrelated MainTabs fixtures and the artwork cache. Each case constructs a [DuoLayoutSnapshotFixture](../../Where/WhereUI/Sources/Developer/DuoLayout/DuoLayoutSnapshotFixture.swift) with its own [loading model](../../Where/WhereUI/Sources/Developer/Flyover/WhereDemoWorldModel.swift). Only the function that supplies the world changes.

```mermaid
flowchart TD
    Images["36 adaptive MainTabs and 8 Lab cases"] --> Shared["Test fixture keeps one build task per process"]
    Shared --> World["One standard demo world"]
    Narrow["3 narrow MainTabs cases"] --> Fresh["Build a fresh standard world for each case"]
    Other["Ordinary providers, previews and the tablet regression"] --> Fresh
    World --> View["Each case owns its loading state, navigation, view and readiness checks"]
    Fresh --> View
```

The private providers in [MainTabsSnapshotTests](../../Where/WhereUI/SnapshotTests/MainTabsSnapshotTests.swift) and [DeviceLayoutLabViewSnapshotTests](../../Where/WhereUI/SnapshotTests/DeviceLayoutLabViewSnapshotTests.swift) pass in `SnapshotWorldFixture.shared.load`. The ordinary providers still use [WhereFlyoverWorld.build](../../Where/WhereUI/Sources/Developer/Flyover/WhereFlyoverWorld.swift). For example, the separate tablet regression uses the ordinary [Lab provider](../../Where/WhereUI/Sources/Developer/DeviceLayout/DeviceLayoutLabView.swift) so that an earlier image cannot preload its model.

[SnapshotWorldFixture](../../Where/WhereUI/Tests/Support/SnapshotWorldFixture.swift) installs the task on the main actor before another caller can start a second build. Later callers await that same task, including after it succeeds. An already cancelled caller starts no work. If a capture disappears during the build, the build continues for other callers. The cancelled model cannot publish a loaded world. A failed build clears the stored task before the error reaches callers, so retry can build again.

[SnapshotWorldFixtureTests](../../Where/WhereUI/Tests/SnapshotWorldFixtureTests.swift) exercises those cases with local fixtures. The project includes the support file in both test bundles. Ordinary lifecycle tests can still exercise independent worlds and Reset Demo.

## What the matched runs measured

On November 17 we ran both suites before and after the change in Debug on an iPhone 17 simulator with Xcode and iOS 27.2. Both runs enabled review diagnostics. Each passed 61 MainTabs captures, eight Lab captures and the separate tablet check. Each needed one successful retry when the first Lab image took longer to settle.

| Work timed | Fresh worlds | Share 44 cases | Time saved |
| --- | ---: | ---: | ---: |
| All MainTabs captures | 124.142 s | 89.315 s | 34.827 s |
| Preparation within MainTabs | 44.635 s | 6.519 s | 38.116 s |
| All Lab captures | 29.099 s | 21.448 s | 7.651 s |
| **All 70 captures** | **153.241 s** | **110.763 s** | **42.478 s (27.7%)** |
| Test runner, including captures | 165.430 s | 124.253 s | 41.177 s (24.9%) |

Both runs covered the same names, dimensions, 378,161,370 pixels and 70 tiles with identical comparison settings. The narrow cases returned to their baseline diagnostics. Narrow Settings matched byte for byte. Two existing Locations differences in native material changed in size by 32 pixels (tabletop) and 27 pixels (book). All assertions passed within the original tolerances.

## Could one capture affect the next?

To check the shared mutable state, a temporary test ran the 61 MainTabs images in reverse, then the eight Lab images in reverse. It used the same reference paths and omitted the independent tablet regression. All 69 passed in 105.700 seconds without retries. The names, dimensions, pixel counts and tiles matched the original matrix. We removed this probe after the check.

The test establishes agreement for those two orders. Before extending sharing to an interactive case, consider whether an edit or even mounting a view could change what the next case reads. On a mismatch, try a fresh world and inspect the changed image before considering any reference update.

## Acceptance and verification

These are the November checks. The [current matrix](README.md#which-images-share-a-world) has since changed. Adding the support file to `Project.swift` required regenerating the project with `./ide --no-open` before reusing it for the full run.

```sh
./test --only WhereUITests/SnapshotWorldFixtureTests --only WhereUITests/WhereFlyoverWorldTests --only WhereUITests/DeviceLayoutLabViewTests
./test --only WhereUISnapshotTests/MainTabsSnapshotTests --only WhereUISnapshotTests/DeviceLayoutLabViewSnapshotTests --timings --review --record never
./test WhereUISnapshotTests --no-generate --timings --review --record never
```

Eight unit tests passed across the three suites. They had also passed with the first implementation that moved the tab bar. Architecture, Swift formatting, symbol lint and tracked guidance checks passed. The working-directory guidance check also picked up an unrelated, untracked 19,768-byte simple-english skill over the size limit. The team temporarily excluded it and restored it byte for byte.

The full WhereUI run passed 67 tests in 62 suites with no retries. All 801 captures matched their references within policy. Names, sizing, 4,414,294,494 pixels and 902 tiles matched the [previous full inventory](../2026-11-17-snapshot-fixture-data/02-demo-seed-inputs.md).

### Why the full run cannot measure the saving

The earlier run omitted `--review`. The new run enabled the extra pixel diagnostics in [AssertSnapshotReference.swift](https://github.com/kyleve/Stuff/blob/e92bcb39a1595e33229e5b547f47fc2f39ea3abb/Shared/SnapshotKitTesting/Sources/AssertSnapshotReference.swift). Comparison took 57.584 seconds longer, while preparation fell by 38.420 seconds and settling by 9.388 seconds. That difference in work makes the two full runs useful for checking coverage only.

| Work timed | Earlier full run without review | Full run with review |
| --- | ---: | ---: |
| Two affected suites within the run | 139.100 s | 110.172 s |
| All captures | 677.761 s | 693.290 s |
| Runner | 732.243 s | 768.385 s |

## Final evidence and outcome

[PR #517](https://github.com/kyleve/Stuff/pull/517) records the results and the [overview](README.md#review-and-delivery) links the final CI checks. The December review also found timing rows, comparisons, logs and independent review notes in the original local archive at `/Users/kve/.codex/visualizations/2026/11/17/01a1e71b-13f1-7c80-8aee-e46d45c92d5b/shared-world-results/`.

The archive's failure-image directory was empty at review, so the 33-pixel observation comes from the November inspection. The original runs used temporary directories matching `/private/tmp/stuff-shared-world-*-20261117`, including `/private/tmp/stuff-shared-world-baseline-20261117`. The baseline directory was no longer present.

## Resume point

Complete. The separate question of how to render the narrow window with a preloaded world was recorded in [STU-121](https://linear.app/kve/issue/STU-121).
