# 03 — Main integration and focused coverage

- Status: complete
- Depends on: [02 — Screen roots](02-screen-roots.md)
- Shared context: [Requirements, exclusions and delivery](README.md)
- Issue: [STU-331](https://linear.app/kve/issue/STU-331/center-main-screen-content-with-inherited-width-policies)

## Summary

Merging the width changes could restore images that main had deliberately removed.

1. **Keep all 65 upstream image deletions.** Production layout stays the same.
2. **Check how the column behaves.** Tests still exercise inheritance, nesting, margins and scrolling.

## What changed on main

While the width change was in review, main removed many repeated images.
Some of those files also showed our new columns. Accepting the branch's
versions would quietly bring back cases the team had decided to drop.
The user asked us to integrate main and reconsider what evidence the
remaining variants provided ([Q-10](README.md#questions-and-decisions)).

## Reconciling the branches

We compared `efe70da7e` with main at `6676b36bc`, which included
[#505](https://github.com/kyleve/Stuff/pull/505) and
[#507](https://github.com/kyleve/Stuff/pull/507). There were 31 conflicts
where one side edited an image the other deleted, plus one guidance conflict.

Merge `cdbdf62cf754bb2cbe0f0af1289e4344f6a33bb6` kept all 65 upstream
image deletions. We retained the rule about one root per scrolling surface
in the shorter shared guidance. We removed a test that repeated literal
stylesheet values. The hosted tests still measure inheritance, nesting,
native margins and retained scrolling, which can fail even when the
constants are correct. This integration changed no production layout.

## Integration findings

After `./ide --no-open` regenerated the graph, the first selection ran
684 WhereUI tests and 167 captures in eight image suites. Two failures
needed different fixes.

**Locations waited for a stale inset.** The synthetic host changed its safe
area. The scroller stayed anchored at the top, yet its child controller
could still report the previous inset. A temporary sequence of 40 changes
failed at normal and accelerated animation speeds. Asking the embedded
navigation controller to lay out its view let all 40 changes settle.

The final [Locations test](../../Where/WhereUI/Tests/LocationsViewTests.swift)
keeps that layout pass and the original four changes. It still waits for
the native frames, checks selection isolation and verifies restoration
after pane replacement. We removed the longer probe. There was no reason
to relax tolerances or change product code. The
[review note](https://github.com/kyleve/Stuff/pull/506#discussion_r4581569416)
records the finding.

**The Settings shell had a real visual change.** Step 02 checked Settings
in isolation. The retained MainTabs image also showed it inside the Duo
shell at the largest accessibility text size (AX5). Both reviewers agreed
the new image showed the intended 600-point column with full-width search
and navigation. We updated that one reference. Its reviewed PNG had
SHA-256 `c83a7b5640869a922ffc653eda754201aed30415d73c0173a08671d802d427c1`.

## Which images we kept

Commit `9d5ab08b9c69d8fbb369db9a4e7ff3f2f9995c61` narrowed five suites
from 71 captures to 53. This was a second decision, separate from both
main's deletions and the new landscape cases removed in step 02.

| Selection at this step | Reason or later correction |
| --- | --- |
| Keep phone variants and one iPad baseline in all five suites. Drop ten iPad dark and increased-contrast variants. | The phone cases already exercised those appearance changes. |
| Drop iPad AX5 in Appearance, Settings and Widgets. Keep it in onboarding and theme selection. | The pager, fixed footer and picker can wrap differently on a tablet. Onboarding kept fixed device frames. The picker kept alternate themes and both right-to-left frames. |
| Drop the five iPad accessibility overlays. | The user wanted tablet annotation coverage too. [Step 04](04-accessibility-coverage.md) reversed this part before merge. |

All 53 retained PNGs were byte-identical across the reduction. Specialized
main-screen cases stayed in place. The independent reviewer
(`merge_coverage_review`) checked the complete Swift diff against main,
the native test fix, all 18 removals, the five selections and the Settings
update. No actionable findings remained at that stage.

## Verification

These were the Xcode 27.2 commands, in order. The first exposed the two
failures above. In the second, all 684 tests in 150 WhereUI suites passed.
Recording the reviewed Settings image intentionally reported a failed
comparison. The third then asserted images with recording disabled.

```sh
./test --no-generate --only WhereUITests \
  --only WhereUISnapshotTests/AboutSettingsViewSnapshotTests \
  --only WhereUISnapshotTests/DataSettingsViewSnapshotTests \
  --only WhereUISnapshotTests/DevicesSettingsViewSnapshotTests \
  --only WhereUISnapshotTests/LicenseViewSnapshotTests \
  --only WhereUISnapshotTests/RegionsSettingsViewSnapshotTests \
  --only WhereUISnapshotTests/MainTabsSnapshotTests \
  --only WhereUISnapshotTests/YearViewSnapshotTests \
  --only WhereUISnapshotTests/LocationsViewSnapshotTests \
  --record never --review --timings

./test --no-generate --only WhereUITests \
  --only WhereUISnapshotTests/MainTabsSnapshotTests \
  --record failed --review --timings

./test --no-generate --only WhereUITests/WhereFlyoverCatalogTests \
  --only WhereUISnapshotTests/MainTabsSnapshotTests \
  --only WhereUISnapshotTests/AppearanceSettingsViewSnapshotTests \
  --only WhereUISnapshotTests/SettingsViewSnapshotTests \
  --only WhereUISnapshotTests/WidgetFeaturesViewSnapshotTests \
  --only WhereUISnapshotTests/OnboardingViewSnapshotTests \
  --only WhereUISnapshotTests/OnboardingThemeSelectionViewSnapshotTests \
  --record never --review --timings
```

Both Flyover catalog tests and all 114 captures in the last run passed.
MainTabs supplied 61. Appearance, Settings, Widgets, onboarding and theme
selection supplied 8, 16, 8, 10 and 11 respectively. Counting MainTabs
once across both selections gives 220 distinct references in 13 suites.
Swift formatting, symbol lint, `./sync-agents --check`, architecture and
default host checks passed. The [step 02 limits](02-screen-roots.md#why-forms-add-space-at-the-sides)
on build modes and physical-device inspection still apply.

## Delivery

The team pushed both commits to [PR #506](https://github.com/kyleve/Stuff/pull/506)
and updated STU-331, the PR body, the API reply and the Settings image
comment. With browser inspection unavailable, GitHub's API supplied the
rendered markup. The publication check covered the body, all 24 screen
comments, human-thread replies and four published image hashes.

## Resume point

Integration is complete. The 53 cases describe this intermediate revision.
[Step 04](04-accessibility-coverage.md) brought the five suites to 58 at
merge.
