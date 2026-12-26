# 01 — Content width

- Status: complete
- Depends on: None
- Shared context: [Requirements, exclusions and delivery](README.md)

## Summary

Wide iPad panes stretched content, but narrowing an entire screen would also move its scroll indicator.

1. **Center content across four screens.** Each screen keeps its own scrolling surface.
2. **Zoom from the tapped month.** The calendar accounts for the column’s new position.

## How the column works

An ancestor can choose a width for its descendants. Each screen then
decides where that width takes effect. This separation lets authors keep
their own scrollers while giving readers the same column across screens
([US-01, US-02 and R-01 through R-05](README.md#user-stories-and-requirements)).
[X-01 through X-03](README.md#exclusions) kept the basic modifier small.

```swift
// Example using the internal modifiers that landed.
ScrollView {
    months
        .padding()
        .whereContentRoot()
}
.whereContentWidth(.wide)
```

[`whereContentWidth`](../../Where/WhereUI/Sources/Shared/WhereContentWidth.swift)
writes an environment value. In this example the nearest override selects
900 points. Omitting it inherits the surrounding choice, which defaults to
600. Fluid takes the available width.

[`whereContentRoot`](../../Where/WhereUI/Sources/Shared/WhereContentRoot.swift)
applies two frames. The inner frame caps the already padded months at the
stylesheet limit. The outer frame fills the pane and centers them. Updating
the limit leaves the scroll view mounted, so a reader can resize a window
without losing their place.

A second root inside the first could silently narrow content again. During
implementation the user asked us to catch this mistake (Q-06). The outer
root marks its descendants. An inner root reports an assertion in debug
and passes its content through in release. Siblings can each have a root.
Overriding a width alone never counts as starting one.

## What each screen needed

Calendar records its measurement anchor **outside** the column. For example,
a centered 600-point column in a 1,210-point viewport starts 305 points from
the left. Measuring from the column would lose those 305 points when placing
the zoom overlay. [CalendarContentViewTests](../../Where/WhereUI/Tests/CalendarContentViewTests.swift)
compares the measured November frame with its rendered accessibility frame,
including the horizontal origin. It exercises widths of 402 and 1,210 points,
resizes with the month mounted and covers both motion settings. Existing
checks cover returning to the estimate and restoring scroll targets.

Timeline kept its eager measurement of the year and rows. When the year
ribbon stays pinned, it gets a sibling root with the same horizontal padding
as the scrolling rows. This keeps their edges aligned even though they
scroll differently. Embedded Timeline excerpts kept their existing layout.

[Elsewhere's list](../../Where/WhereUI/Sources/Elsewhere/ElsewhereRegionList.swift),
[Locations cards](../../Where/WhereUI/Sources/Primary/LocationsCardsView.swift)
and [Locations states](../../Where/WhereUI/Sources/Primary/LocationsScreen.swift)
could apply the modifier directly inside their scrollers. Navigation and
selection stayed above the adaptive branches. The links point to the
current views after later extractions. At merge, Calendar and Timeline
placed their roots in `CalendarContentView` and `PresenceTimelineList`.

## Execution record

On November 15, 2026, work began in a clean checkout of the
[reviewed base](README.md#initial-plan-review) with Xcode 27.2. Symbol lint
found six existing raw symbols in SnapshotKitTesting's rendering fixtures.
The separate prerequisite `7439e2312` used the existing SFSafeSymbols
dependency for the same icons. Giving a nested observable fixture file
scope also let its generated extension compile.

The modifier and stylesheet landed on the branch in `5da5c805f`.
[WhereContentRootTests](../../Where/WhereUI/Tests/WhereContentRootTests.swift)
hosts three siblings in a 1,200-point viewport. One follows the inherited
policy and two override it. After resizing to 320 points, all three fit.
The test checks the same native scroller and offset throughout.

| Check at this stage | Result |
| --- | --- |
| Focused `WhereContentRootTests`, `WhereStylesheetTests` and `SnapshotImageRenderingTests` | 53 passed with `./test --no-generate` and one `--only` selection per suite. |
| First broad rollout | Two of 715 tests failed because new snapshot names collided in the Flyover catalog. We gave cases distinct names, stopped the old image run and rebuilt. |
| Rebuilt rollout | All 715 tests in 153 suites passed. Fourteen image tests identified 18 new references and 73 differences. |
| After integrating `ff3f9ec8` | Main added a dark landscape Device Layout Lab case. Its Calendar needed the same update, bringing the changed references to 74. |

Image review covered narrow phones, landscape tablets, Duo, large text,
both themes and the surrounding app screens. It confirmed the wide columns,
full-width backgrounds and aligned ribbons. Some narrow Locations captures
also shifted one card vertically by one pixel. Top alignment did not remove
the shift. The user accepted that rounding difference (Q-07), so we stopped
a comparison with the old Locations and Timeline source, restored the
working source and kept the two frames. We recorded the reviewed changes
and asserted them separately.

Independent review covered the groundwork and rollout from `2193072f6`
through `5da5c805f` plus the pending screen changes, then checked integration
against `ff3f9ec8`. It found no remaining actionable issue. At this stage
review of the nesting paths was limited to source. [Step 02](02-screen-roots.md)
added a way to exercise the fallback.

## Acceptance and verification

The following historical selection passed at the initial delivery
`3b467e91d4cdf4583d62b4f3614c9716a0a8a1ad`. It ran 717 WhereUI tests in
153 suites and 14 image tests covering 325 captures in ten suites. Swift
formatting, typed-symbol lint, architecture and default host checks passed.

```sh
./test --no-generate --only WhereUITests \
  --only WhereUISnapshotTests/CalendarContentViewSnapshotTests \
  --only WhereUISnapshotTests/DeviceLayoutLabViewSnapshotTests \
  --only WhereUISnapshotTests/ElsewhereViewSnapshotTests \
  --only WhereUISnapshotTests/LocationsViewSnapshotTests \
  --only WhereUISnapshotTests/MainTabsSnapshotTests \
  --only WhereUISnapshotTests/PresenceTimelineListSnapshotTests \
  --only WhereUISnapshotTests/YearViewSnapshotTests \
  --only WhereUISnapshotTests/RootViewSnapshotTests \
  --only WhereUISnapshotTests/EstimatedTimeFeaturesViewSnapshotTests \
  --only WhereUISnapshotTests/PlacesYearFeaturesViewSnapshotTests \
  --record never --review --timings
```

## Outcome

The team opened [PR #506](https://github.com/kyleve/Stuff/pull/506) and
updated [STU-331](https://linear.app/kve/issue/STU-331/center-main-screen-content-with-inherited-width-policies).
Four screen comments illustrated the change and another recorded the
nesting limitation. With browser inspection unavailable, the reviewer
checked GitHub's rendered markup and matched all six published PNGs to the
reviewed Git LFS files.

## Resume point

This step merged with the rest of #506. [Step 02](02-screen-roots.md)
explains why review removed all 18 newly added landscape references while
keeping the width behavior.
