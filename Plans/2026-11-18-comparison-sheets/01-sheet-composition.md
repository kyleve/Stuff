# Measure and reduce comparison sheet overhead

Status: complete. This experiment follows the [PR 530 baseline](../2026-11-18-snapshot-performance/README.md) and covers [R-01 through R-03 and X-01](README.md#scope-and-decisions). [PR 531](https://github.com/kyleve/Stuff/pull/531) contains the trial. [PR 535](https://github.com/kyleve/Stuff/pull/535) merged both changes.

## Summary

Arranging finished snapshots into a labeled sheet added another wait and an expensive PNG write.

1. **Compose sheets faster without changing their layout.** All 57 replayed sheets matched pixel for pixel.
2. **Catch a bad panel even if the full sheet passes.** The whole-sheet check still catches moved labels and spacing changes.

## How a single panel can fail a sheet

Imagine one bad panel on a page of eight. Across the whole page, the changed area may be small enough to pass. The test first checks each new panel against its own crop of the approved PNG. It carries any failure forward when it checks the finished sheet. That second check also catches changes in headings, spacing and panel positions.

The [assertion](../../Shared/SnapshotKitTesting/Sources/AssertSnapshotReference.swift) still makes both checks. The diagram follows a sheet with an approved reference. We saved time drawing the grid and copying the PNG.

```mermaid
flowchart TD
  Panels[Finished panel images] --> Compare[Check each approved crop]
  Compare --> Grid[Draw the grid after layout]
  Grid --> Writer[Copy the PNG with measured panel bounds]
  Writer --> Sheet[Check the whole sheet and map]
  Compare -->|Keep any panel failure| Verdict[Final verdict]
  Sheet --> Verdict
```

## Where the assertion spends its time

We timed each stage once per sheet on an iPhone 17 simulator running iOS 27.2. These are sums across all 57 sheets, starting after the last panel of each sheet. The control was [PR 530](https://github.com/kyleve/Stuff/pull/530) at `7580962fd`. The candidate was [the trial implementation](https://github.com/kyleve/Stuff/commit/c3f2d24c41d3ab2c3e59d94680ce73509b5946ed). All timing pairs below refer to those branches.

| Work after panel capture | Control | Candidate |
| --- | ---: | ---: |
| Compare panels with approved crops | 3.962 s | 4.019 s |
| Mount, lay out, wait for and draw the grid | 20.524 s | 5.206 s |
| Encode the sheet and attach its map | 4.581 s | 0.045 s |
| Describe differences for `--review` | 7.919 s | 7.736 s |
| Verify the whole sheet | 5.855 s | 4.924 s |
| **Total** | **42.840 s** | **21.930 s** |

Nearly all the savings came from drawing the grid and writing the file. The five suites that only produced sheets took 78.123 s and 58.318 s with these timers in place. Removing the timers gave nearly the same result in the [normal runner](#normal-runner-results).

## Fixed-input replay

Capturing live views twice could hide a difference introduced by the grid itself. We saved the 114 panel PNGs and took the labels and identities from the approved maps. A second investigator fed each set of panels to both versions of the grid at the simulator's display scale. The ordinary wait ran first for 29 sheets and immediate layout ran first for 28.

[SnapshotImageGrid](../../Shared/SnapshotKitTesting/Sources/SnapshotImageGrid.swift) still mounts the SwiftUI grid. That lets SwiftUI wrap labels, arrange rows and report where each image landed. The renderer converts those bounds to pixels and checks that each rectangle fits the canvas and matches the source image's size. Only this private grid of finished images and fixed-font labels changed to `settle: .immediate`. The views that produced the panels still follow their own readiness rules.

| Replay across 57 grids | Ordinary wait | Immediate layout |
| --- | ---: | ---: |
| Time in the settling step | 16.085 s | 0.164 s |
| Total time to produce the grids | 20.718 s | 4.989 s |

Dimensions and placements matched. Every one of **203,260,860 normalized RGBA pixels** matched, including the headings and gaps between panels. If the grid starts loading content or moving labels after layout, repeat this comparison before relying on immediate capture.

## Metadata writer experiment

The approved PNG carries a versioned panel map in its Description field. The old writer called `image.pngData()` even though the renderer already had the normalized PNG. We first tried passing those bytes to the old writer. We also tried ImageIO's `CGImageDestinationCopyImageSource`, which can copy the compressed image while changing its metadata.

| Writer applied to the same 57 grids drawn with the ordinary wait | Time |
| --- | ---: |
| Encode again, then use the original writer | 4.280 s |
| Reuse the PNG with the original writer | 2.422 s |
| Copy the compressed image with ImageIO | 0.041 s |

Every panel and sheet passed with each combination of grid and writer. Review reported the same counts, maximum RGB differences and affected bounds. Compared with the **approved references**, 21 sheets had no changed RGB pixels and 36 had differences within tolerance. The exact match in the grid replay compares the **two implementations** on the same inputs.

### Why the writer copies the original tags

The first copy prototype lost the EXIF ColorSpace tag. Starting with the source metadata and then setting Description preserved all decoded ImageIO properties in a desktop check of the 57 references. [SnapshotImageReference](../../Shared/SnapshotKitTesting/Sources/SnapshotImageReference.swift) now merges that metadata into the destination.

A second iOS replay checked the final writer against the original. All 57 sheets retained the source color-space tag, decoded pixels, panel maps and verdicts.

| Final replay | Original writer | Copy with source tags |
| --- | ---: | ---: |
| Time to write the files | 4.307 s | 0.042 s |
| Total encoded bytes | 90,229,954 | 88,940,279 |

Two sheets illustrated why byte equality alone would be misleading. One writer reproduced the approved file exactly. The other produced different bytes, so review compared the images and reported zero changed RGB pixels. A change in metadata serialization alone can cause this.

## Normal runner results

We removed the temporary probes and ran the two versions in sequence on the same worktree simulator. We used `./test --no-generate --record never --timings --review` with `--only-file` for the six owning suites in `WhereUISnapshotTests`.

Five suites produced 55 sheets from 110 panels. Their names end in `SnapshotTests` and begin with `LocationForecastPanel`, `LocationForecastSummary`, `PrivacyPassportCard`, `RegionSummaryCard` and `RegionWelcomeCard`. We counted `CalendarContentViewSnapshotTests` separately because it contributed the other two sheets alongside 62 ordinary captures.

| Elapsed time | Control | Candidate |
| --- | ---: | ---: |
| Five suites producing only sheets | 78.243 s | 58.173 s |
| Within their 110 panel captures | 36.848 s | 37.093 s |
| Remaining time in those suites | 41.395 s | 21.080 s |
| All seven selected test functions, including Calendar | 117.438 s | 96.756 s |
| Runner test phase including process overhead | 130.751 s | 107.561 s |

The five suites saved **20.070 s (25.7%)**. RegionSummaryCard alone produced 28 sheets and went from 36.134 s to 26.762 s. Panel capture took about the same time, which places the savings after capture.

Both runs passed the same 176 captures with zero retries. Identities, dimensions, tile counts, readiness policies and settle outcomes matched. The 352 recorded settle calls cover ordinary images and panels. The grid's own wait appears only in the separate stage measurements above.

The verification plan also called for recording, invalid metadata, wrapped labels, multiple rows, odd pixel heights and panels with different budgets. The trial's `SnapshotKitTestingTests` bundle passed 175 tests in 32 suites, including expected failures. SwiftFormat, agent guidance and diff checks passed. Independent review compared the patch, stage timings, replay and normal runs against the control and found no outstanding correctness issue.

## CircleCI

The [control job](https://app.circleci.com/workflow/df6d565c-6c0f-450f-a067-ce45ea4fd1f5/job/e2998bf0-229f-4fe0-bb99-367433cb4bab) and [candidate job](https://app.circleci.com/workflow/3d287a3e-6209-463a-b589-f15dbd3ffcbc/job/00ea1ff5-8169-43b1-8e5f-24074338a7cb) used the same shard assignments. The control ran at `62984d360`, before a documentation update with no runtime changes.

| Measurement | Control | Candidate |
| --- | ---: | ---: |
| Summed JUnit durations for the five suites | 98.500 s | 74.066 s |
| Within their panel captures | 43.188 s | 43.067 s |
| Remaining time in those suites | 55.312 s | 30.999 s |
| Elapsed time for the entire snapshot job | 484.078 s | 412.730 s |

The five suites took **24.8% less time**, saving 24.313 s outside panel capture. The whole job also finished sooner, but worker 0 ran its test phase 66.702 s faster without owning a single sheet. The slowest worker switched from 0 to 2. We cannot attribute the whole job's improvement to this change.

Both jobs passed all 57 sheets and covered 935 capture identities across 78 functions in 71 suites, with matching dimensions and tile counts. One MainTabs accessibility capture needed a second attempt on the candidate. All four CircleCI jobs and six [GitHub checks](https://github.com/kyleve/Stuff/actions/runs/44321033088) passed at `c3f2d24c4`.

## Full local run and delivery

The complete `./test --no-generate --snapshots --timings --review --record never` run saved **23.144 s (3.05%)** in the test phase.

| Full local run | Control | Candidate |
| --- | ---: | ---: |
| Test phase | 757.995 s | 734.851 s |
| Sum of XCTest function durations | 732.122 s | 706.943 s |
| Five suites producing only sheets | 78.890 s | 58.421 s |

Both runs passed 78 functions in 71 suites without retries. Each covered 935 captures, 1,014 tiles, 4,797,647,739 pixels and 1,818 ordinary or panel settle calls. The [original verification record](https://github.com/kyleve/Stuff/blob/956c210ee1ea360570a1d95927d7ff76f445ce85/Plans/2026-11-18-comparison-sheets/01-sheet-composition.md) preserves the branch results for [STU-123](https://linear.app/kve/issue/STU-123).

### What reached main

[PR 531](https://github.com/kyleve/Stuff/pull/531) closed without a separate merge. [Commit `a558c9a44`](https://github.com/kyleve/Stuff/commit/a558c9a4491e91029223e8b437df33095f5c1a43) brought both changes and their regression tests into [PR 535](https://github.com/kyleve/Stuff/pull/535). That commit applied them to the mainline renderer, which kept comparison on the main actor. The trial branch also contained earlier work on background comparison that the combined PR omitted. Treat the timings above as a comparison between the trial branches.

At `e7f6b738b`, [grid tests](../../Shared/SnapshotKitTesting/Tests/SnapshotImageGridTests.swift) still exercise wrapped headings, multiple rows, an odd pixel height, exact crops and the decoded canvas. [Reference tests](../../Shared/SnapshotKitTesting/Tests/SnapshotImageReferenceTests.swift) check the color-space tag, invalid maps and the case where a panel fails inside an otherwise acceptable sheet. SnapshotTesting still owns recording.

No approved images changed for this experiment. A [later accessibility update](../2026-11-18-snapshot-dependency-settling/02-annotation-refresh.md) deliberately refreshed 11 sheets, including two that grew taller. The new maps let subsequent comparisons find those panels at their new positions. This experiment is complete.
