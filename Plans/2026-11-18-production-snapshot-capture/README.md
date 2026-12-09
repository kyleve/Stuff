# Single-mount snapshot capture

By the time UIKit measures a calendar's height, the view may already show the finished month. The ordinary renderer could take that view off screen, attach it again for the picture and wait a second time for the pixels to stop changing. Snapshot authors wanted to skip that work wherever the measured view already showed the right picture (US-01).

[PR #541](https://github.com/kyleve/Stuff/pull/541) merged two ways to draw a view while it is still attached to the test window. The rollout covered 478 of the 902 reference images at the time. The timed candidate cut the local test phase by **115.875 seconds (15.2%)**. A [Flyover fix before merge](01-adopt-and-verify.md#what-changed-before-merge) illustrates why each test still has to decide when its content is ready.

## Scope and evidence

The owner requested a rollout against `main` that included images from all three earlier trials. [Plan 01](01-adopt-and-verify.md) covers the whole rollout. [STU-121](https://linear.app/kve/issue/STU-121) tracks the wider investigation.

| ID | What the rollout had to show |
| --- | --- |
| R-01 | Tests from all three trials could use the faster paths for the images verified there. |
| R-02 | Each fixture could keep the standard renderer. Measurement, minimum waits, hooks, accessibility annotations, scroll and inset corrections, and independent panel comparisons still had to work. |
| R-03 | Run the ordinary suite on the same simulator before and after the change. Check which path each view or panel actually took, compare every reference and measure the full test phase. |
| X-01 | Leave the references intact. Frame caching and the experimental runner were outside this rollout. |

## Why tests opt in

[Prototype PR #540](https://github.com/kyleve/Stuff/pull/540) closed without merging. Its [component trial](https://github.com/kyleve/Stuff/blob/59395f313/Plans/2026-11-18-requested-snapshot-frames/03-broader-single-mount.md) fitted and drew small views directly on the native host. All 74 images that already allowed immediate capture matched their PNGs byte for byte.

The [suite trial](https://github.com/kyleve/Stuff/blob/59395f313/Plans/2026-11-18-requested-snapshot-frames/05-suite-coverage.md) kept the view attached after measurement. That saved little until the renderer also skipped the second wait. Of the 404 images selected for this path, 362 matched the live controls exactly in both run orders. The other 42 differed by at most two levels per eight-bit channel.

A passing comparison could still hide an unfinished view. On the iPad Flyover list, for example, a loading indicator took the place of the Widget preview. That is why the owning test chooses a mode and the renderer checks whether it can honor it. New tests default to standard capture.

## Decisions and review

**Q-01 · Closed · R-01. Which trial images counted?** Reviewers matched distinct reference paths across the trial manifests. The first group included six InstallerKit cards and eight hatched calendars that also appeared in the broader experiment. Each counted once, under measured capture. The four [Year picker](../../Where/WhereUI/SnapshotTests/YearViewSnapshotTests.swift) images kept their one-second minimum because the glass looked different on the component host.

| Source of references | Total | Draw after measurement | Immediate component | Standard |
| --- | ---: | ---: | ---: | ---: |
| First trial | 92 | 14 | 74 | 4 |
| Next trial | 200 | 147 | 0 | 53 |
| Rest of the trial suite | 585 | 243 | 0 | 342 |
| Added on main since the trials | 25 | 0 | 0 | 25 |
| **Rollout** | **902** | **404** | **74** | **424** |

**Q-02 · Closed · R-02. Which views still needed the final wait?** Besides the iPad list, the two populated [Presence Timeline](../../Where/WhereUI/SnapshotTests/PresenceTimelineListSnapshotTests.swift) images at the largest accessibility text size (AX5) needed time for a toolbar symbol to finish resizing.

Early WebKit draws sometimes lost the bottom of a page. All 24 web images kept the wait. The later [installer optimization in #559](https://github.com/kyleve/Stuff/pull/559) lets a [batch of documents](../../Shared/SnapshotKitTesting/Sources/AssertHTMLSnapshots.swift) share a web view and still uses standard capture.

**Q-03 · Closed · R-03. Did the trial choices still apply on main?** At `e19c63f77`, 97 existing references had changed and 25 were new. Git showed that all 478 selected files still matched their trial versions. The [production run](01-adopt-and-verify.md#result) checked the actual path taken across all 902 files.

## Checkpoint

**Complete.** The owner authorized planning, implementation and a reviewed PR into main. [Plan 01](01-adopt-and-verify.md) merged in `dd612e9c4`. No step remains in this series.

On December 2, 2026, the documentation review checked the plan against the merged changes, the [current capture API](../../Shared/SnapshotKitTesting/README.md) and its tests at `e7f6b738b`. The counts and timings describe the rollout. This review did not rerun the suite.
