# 02 — Snapshot phase one

- Status: complete
- Depends on: [01 — Unit tests and guidance](01-unit-tests-and-guidance.md)
- [Requirements and exclusions](README.md#outcome-and-requirements) cover R-03, R-05, X-01 and X-02.

## Summary

Several snapshots showed the same layout, but two fold positions with identical dimensions can expose different bugs.

1. **Remove 29 redundant images across five suites.**
2. **Keep every Locations pose in the tab container.** Separate tests still exercise the transition during a fold.

## Why the fold matters for Locations

A folded device can reserve part of the display while leaving the same outer dimensions.
Settings looked the same in several such poses. Locations uses the reserved regions to lay out its panes, so an identical viewport size alone was a poor reason to drop a Locations image.
The review kept every Locations pose in the tab container, including the selected region in tabletop, and kept the unit checks for what happens *during* a fold.

## Which images remained

At branch commit `d36763ed8`, five suites lost 29 PNGs. That brought the original inventory from 954 to 925.
AX5 below means the largest accessibility text category. An annotated capture shows accessibility elements.

| Suite | Before | After | Coverage at this step |
| --- | ---: | ---: | --- |
| YearView | 20 | 12 | Loaded on phone in light, dark, AX5 and annotated form, plus light iPad. Empty and restored overview kept both phone appearances. |
| MainTabs | 75 | 61 | Distinct adaptive layouts, Locations selection, focused Elsewhere integration, one light WelcomeYear image and the WelcomeLocations variants. |
| LocationsView | 57 | 54 | All loaded scenarios and the separate navigation bar and inset checks. |
| UpdateFailureCard | 10 | 7 | MissingFeed in light and dark. OfflineCached shows the extra cached-data message and kept all five appearances. |
| Inspector | 4 | 3 | Strict light SwiftData comparison and both appearances of the root. |

YearView and LocationsView each retained loading, empty and failed states on the open inner portrait display (`innerPortrait`).
Each dropped the matching three tabletop images. The Locations probe still checks the initial navigation bar and top inset while loading and after failure.

Inspector was a different tradeoff. The dark SwiftData search placeholder could render at two widths about 3% apart.
Replacing the reference would simply switch which width failed. The suite dropped that quarantined comparison.
[STU-20](https://linear.app/kve/issue/STU-20) preserves the investigation. The [Inspector suite](../../Shared/Inspector/SnapshotTests/InspectorSnapshotTests.swift) still lacks that comparison at `e7f6b738b`, so its passing results cannot establish a renderer fix.

## Why MainTabs needed a separate preview list

Removing a reference should still leave a useful state such as `FlatElsewhere` available for browsing.
Reusing the capture list directly caused two problems that image assertions missed.

- A capture can repeat the same case name for different configurations. SwiftUI identifies a case in the preview sheet by group and name, so those repetitions collided.
- A capture calls setup hooks before measuring and rendering. Xcode previews skip those hooks, which left Elsewhere without its prepared report and artwork.

Independent review caught both. [MainTabs.PreviewScenarios](../../Where/WhereUI/Sources/MainTabs.swift) kept equivalent poses and the Flat example, emitted 35 unique cases at the time, and prepared Elsewhere from a task on the mounted preview.
The change preserved Flyover states. [SnapshotKit](../../Shared/SnapshotKit/AGENTS.md) records both preview constraints.
Follow-up review found no remaining issue. The test build compiled the preview code. The original verification did not include rendering previews in Xcode.

## Progress and evidence

The implementation narrowed selections at their declarations and kept capture frames, readiness requirements and comparison budgets.
The review compared filenames and hashes, then matched the identities emitted by the runs to every retained reference.
Any difference in a surviving image would have needed investigation before recording.

| Original check | Result |
| --- | --- |
| `./test --snapshots --record never --timings`, selecting the five suites above with `--only` | Eight test declarations passed. All 137 retained references matched with unchanged bytes. The Locations probe passed in both states. |
| Fresh build after the preview correction, using `./test --no-generate --record never --timings` | 15 unit tests passed and `WhereUISnapshotTests/MainTabsSnapshotTests` matched all 61 images again. |
| Swift formatting, diff whitespace and `./snapshot-shards check` | Passed, with 71 suites in the shard inventory. |

The second run selected MainTabsTests, MainTabsTestsDuo, YearViewTests, LocationsViewTests, LocationsViewTestsDuo, WhereFlyoverCatalogTests and WhereFlyoverDataTests.
The original temporary logs were `/private/tmp/stuff-test-reduction-phase-one.log` and `/private/tmp/stuff-test-reduction-phase-one-final.log`, with timing output alongside them.

## Resume point

Complete in [#505](https://github.com/kyleve/Stuff/pull/505). [Step 03](03-snapshot-phase-two.md) reviewed repeated tablet variants.

The counts above describe this step. [Later calendar work](../2026-11-17-snapshot-reviewability/README.md) in [#521](https://github.com/kyleve/Stuff/pull/521) moved much of YearView's appearance coverage to the smaller mode picker.
At `e7f6b738b`, YearView still has 12 references, including five picker images. MainTabs has 59.
