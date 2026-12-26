# 04 — Measure five fixtures as soon as their size is known

- Status: complete
- Depends on [plan 03](03-controlled-experiments.md).
- Implements [R-04 and exclusions X-02 through X-04](README.md).

## Summary

Waiting for a fixed-height map to finish drawing delays measurement without improving the size estimate.

1. **Measure five groups of fixtures immediately.** Only the verified providers opt in.
2. **Keep the final wait for drawing.** Screens such as Settings still wait for layout before sizing.

## Why a map can finish drawing later

A flight review row has a map whose height is fixed. Waiting for the map to finish drawing tells the test nothing new about how tall to make the image. It still matters when saving the image. The change lets the sizing pass proceed immediately and keeps the final wait for the form and map.

That distinction saved time in five groups of snapshots. It also explains why the change belongs next to each fixture. A blanket rule for views with ready data would have cut off [Settings](../../Where/WhereUI/Sources/Settings/SettingsView.swift) in every variant we tried.

## Selected changes

The five providers opt in with `measurementReadiness: .immediate`. The [capture code](../../Shared/SnapshotKitTesting/Sources/SnapshotImageRendering.swift) still resolves geometry, hosts the final view and applies its usual settling policy. No shared default, public API, model builder, reference or configuration matrix needed to change.

| Provider | Why measurement can start |
| --- | --- |
| [UpdateBuildView](../../Shared/InstallerKitUI/Sources/UpdateBuildView.swift) and [UpdateHistoryView](../../Shared/InstallerKitUI/Sources/UpdateHistoryView.swift) | Fresh cached catalogs and a fixed fixture clock keep automatic refresh in the cache. |
| [FlightReviewPointRow](../../Where/WhereUI/Sources/Resolution/FlightReviewPointRow.swift) | The fixture supplies the point data and the map already has its height. |
| [PrivacyPassportCard](../../Where/WhereUI/Sources/Settings/PrivacyPassportCard.swift) | The disclosure text is supplied. Motion changes the appearance without changing layout. |
| [OnboardingThemeSelectionView](../../Where/WhereUI/Sources/Onboarding/OnboardingThemeSelectionView.swift) | The selection is supplied. Artwork fills space the card has already reserved. |

Onboarding also moved its artwork load from `onReadyToSnapshot` to `prepareForCapture`. Previously the test waited for content, loaded the artwork, then waited again. Now the first wait covers the mounted cards displaying the prepared artwork. Ten cold-process images matched exactly and both theme specimens visibly included the California artwork. Their capture time fell from 12.536 to 6.076 seconds.

## What landed and what changed later

The original stack split [the experiment and regression tests](03-controlled-experiments.md) at `433450cba` from [the fixture changes](https://github.com/kyleve/Stuff/commit/1ef9b92b70a925370f181215ce70888b126d7c71) on `perf/snapshot-render-settling`. [#525](https://github.com/kyleve/Stuff/pull/525) and its tracing dependency [#524](https://github.com/kyleve/Stuff/pull/524) closed without merging.

[Commit a9c080a3c](https://github.com/kyleve/Stuff/commit/a9c080a3c48710d10389495133402ea4183aa4a8) brought the five providers and [real UIKit hierarchy tests](../../Shared/SnapshotKitTesting/Tests/SnapshotRenderingSupportTests.swift) to main through [#535](https://github.com/kyleve/Stuff/pull/535). It left behind the experimental tracing tools, renderer variants, image exports and delays. The extraction matched all six Swift files from the tested revision.

At `e7f6b738b`, all five providers still use immediate measurement. Since [the onboarding redesign](https://github.com/kyleve/Stuff/commit/f2a197cb688d306d4621c664847c8e6eed8029e1), [onboardingSnapshot](../../Where/WhereUI/Sources/Onboarding/OnboardingSnapshot.swift) forwards the measurement choice, prepares sample-region artwork and prewarms the background when transparency permits. The California artwork check predates that redesign.

## Implementation evidence

All results here come from the original stack at `1ef9b92b7` and its controls. The [experiment](03-controlled-experiments.md#measurement-and-preparation) compared two pairs of ordinary and earlier runs and a separate delayed capture. All 62 selected images matched exactly. Those pairs saved **18.938 seconds of capture work on average (34.69%)**. The following checks exercised the actual declarations after removing the experimental adapters.

- After a clean rebuild, `./test SnapshotKitTestingTests --no-generate --no-build` passed 163 functions in 30 suites. Four intentional assertion and retry probes accounted for seven expected issues. The framework checks covered render noise, quiet intervals, timeouts, starvation, cancellation, retries and host cleanup.
- With the five suites selected by `--only`, the rebuilt image run passed 62 captures in five functions. The test phase took 53.753 seconds, including 35.899 seconds of capture and 18.466 seconds of settling. All 62 measurements skipped sampling. All 62 final content waits ran. No post-action waits or retries remained in this selection.
- `./swiftformat --lint` passed for all six Swift files. `git diff --check` also passed.

### Full local validation

The full serial run used `./test --snapshots --no-generate --record never --review --timings`. Both it and the [plan 02 control](https://github.com/kyleve/Stuff/blob/0c70aabfaffee08342c96deeec04d48b486fbe9a/Plans/2026-11-17-snapshot-settling-investigation/02-classify-costs.md) enabled review and timings. The comparison excludes builds and generation.

All 935 captures and 78 test functions passed without retries or new references. Some capture IDs repeat, so review compared the count of each identity as well as the names. Sizing, 4,797,647,739 pixels, 1,014 tiles and final policies matched. The seven cases that changed late in MainTabs, PlanningRegionPicker, Root and Flyover all passed. The entire suite met existing reference assertions. Exact PNG equality was checked only for the selected experimental comparisons.

| Local measure | Control | Implementation | Difference |
| --- | ---: | ---: | ---: |
| Capture work | 778.670 s | 760.788 s | 17.882 s faster (2.30%) |
| Test phase | 872.092 s | 855.283 s | 16.809 s faster (1.93%) |
| Five selected families | 53.860 s | 35.235 s | 18.625 s faster (34.58%) |
| Other captures | 724.810 s | 725.553 s | 0.743 s slower (0.10%) |
| All settling | 463.403 s | 447.534 s | 15.869 s faster |
| Calls that sampled pixels | 1,265 | 1,193 | 72 fewer |
| Calls that returned immediately | 563 | 625 | 62 more |
| Sampling passes | 6,066 | 5,756 | 310 fewer |

The call counts explain the change. Sixty-two measurements switched to immediate completion and ten onboarding actions no longer needed another wait. Of the remaining 447.534 seconds of settling, drawing took 326.818 seconds and suspension took 108.067 seconds. Both are already included in capture work.

This single full pair checked coverage and agreed with the direction of the repeated focused trials. It gives only one observation of the effect on the whole suite.

### Isolated CI verification

The automatic stacked-branch run was marked `not_run`. Manual CircleCI pipeline #2526 (`a1f51e15-17d6-467a-8fc8-9ea612deb573`) used `manual_full_gate: "true"` on the same implementation. Its [workflow](https://app.circleci.com/workflow/e1adb427-f700-40ad-987d-b843e9fceef6) passed build, unit, audience and snapshot jobs in 731 seconds elapsed. [GitHub CI](https://github.com/kyleve/Stuff/actions/runs/44186048572) had already passed that revision.

Four workers ran 935 captures and 78 functions in 71 suites. The fifth had no assignments. There were no retries. The workers accounted for all 1,818 calls, including 1,193 sampled and 625 immediate. Review checked identities, geometry, tiles, minimum waits, quiet intervals and maximum budgets. Only the expected 62 measurement changes and ten removed post-action waits differed.

| CI measure | Control | Implementation | Difference |
| --- | ---: | ---: | ---: |
| Five selected families | 64.421 s | 42.569 s | 21.852 s faster (33.92%) |
| Capture work summed across workers | 1,055.576 s | 1,120.479 s | 64.903 s slower |
| Snapshot job elapsed time | 441.713 s | 498.504 s | 56.791 s slower |

Other families took 86.755 seconds longer in aggregate, more than offsetting the saving. The pair supports the targeted change but **does not establish an overall CI speedup**. Summing the work of parallel workers also gives a different quantity from the time a developer waits for the job.

Across workers, settling took 609.889 seconds. Drawing accounted for 498.887 seconds, suspension 93.893, layout 5.379 and pixel checks 1.861. The remaining 9.867 seconds were outside those operations. This CI run used the retained renderer. It cannot answer how the experimental color format would perform there.

## Completion review and delivery

Independent review checked the provider diff against `433450cba` and the whole original change against `2fd1cdfaa`. It followed model lifetimes, hook forwarding and cutsheet panels, then recomputed the local inventories, seven late changes, test identities and timings. The CI collector and a second reviewer reconciled the raw records with uploaded summaries and local coverage. Every worker passed staging with `--require-complete`. Only sub-nanosecond rounding differences remained.

The original runs wrote temporary output and sibling logs under `/private/tmp/stuff-settle-final-{guards,framework,focused,full}/`. The [recorded local archive](03-controlled-experiments.md#evidence-cleanup-and-review) used `local-{guards,framework,focused,full}/` and `ci/`. The CI records included trace and capture JSONL, summaries, JUnit, step output, source and assignment metadata, and verification. Successful jobs did not upload full Xcode logs or result bundles.

## Review and resume point

The accepted work is complete. [STU-121](https://linear.app/kve/issue/STU-121) tracks the broader investigation. [Plan 03](03-controlled-experiments.md#other-repeated-stages) explains why Root, Device Layout and DevicesSettings need separate cancellation checks, and why PlacesYear artwork merits its own comparison. The later sampling trials are recorded there too. The CI effect of changing color format remains unmeasured in this series.
