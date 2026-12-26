# 02 · Keep shared controls usable when their parents change

**Status** · complete. This work followed the [Installer pilot](01-installer-pilot.md)
and applies the [shared requirements and exclusions](README.md#stories-and-requirements)
to the rest of the shared packages, including previews and test hosts.

## Summary

Moving a control into its own view can lose selection or loaded data when the control disappears.

1. **Keep the whole interactive control together, including its hit area and styling.**
2. **Leave lasting state with the containing screen.** Inspector keeps its place when a selected row goes away.

## When the selected row disappears

Open a row in Inspector, cancel deletion, go back and load another page.
The row can disappear while the detail screen is open. If the row owned
selection or the loaded pages, returning could lose the table's place.
The migration gave the row a name and left that state on the table.
The same decision comes up in browsers, drawing surfaces and capture tests.

The linked reviews below record each group of changes. All four groups
landed together in [PR #593](https://github.com/kyleve/Stuff/pull/593).
Measurements and checks describe that implementation.

## Inspector and Periscope keep their place

[EntityTableView](../../Shared/Inspector/Sources/EntityTableView.swift)
holds the loaded rows, filter, page count and current selection. Its
[17-line row button](../../Shared/Inspector/Sources/EntityTableContent.swift)
receives a row and a selection callback. The labels, padding, plain style and
hit shape move together, so the full row stays tappable. The pinned column
headers still belong to the grid. The 21-line
[related row button](../../Shared/Inspector/Sources/RelatedRowButton.swift)
has its own file.

Opening a confirmation and agreeing to delete are two different actions.
[InspectorDeleteButton](../../Shared/Inspector/Sources/InspectorDeleteButton.swift)
keeps the destructive action inside the native dialog. The
[sidebar](../../Shared/Inspector/Sources/InspectorSidebar.swift) has a
different reason to keep two button expressions together. One control
switches between mutually exclusive choices for the next launch.

[PeriscopeViewer](../../Shared/Periscope/PeriscopeTools/Sources/Viewer/PeriscopeViewer.swift)
keeps its store, search, filters, destinations and export presentation.
The nearby span and export buttons request those actions. Both modules'
hosted tests use the same accessibility support to activate real controls.

[Review #615](https://github.com/kyleve/Stuff/pull/615) records the behavior
and image checks. The [Inspector test](../../Shared/Inspector/Tests/EntityTableInteractionTests.swift)
selected a row, cancelled deletion, returned and paged from two to four rows.
The [Periscope test](../../Shared/Periscope/PeriscopeTools/Tests/PeriscopeViewerInteractionTests.swift)
parsed the seeded event from the exported newline-delimited JSON. Separate
simulator taps opened Span Tree and Span History, returned to Logs and
exercised filters, search and export.

## Installer shares routes and notices

The [browser test](../../Shared/InstallerKitUI/Tests/UpdateBrowserViewTests.swift)
follows the same typed routes to history and individual builds as the app.
Keeping those destinations intact let the migration reorganize the rows
without changing navigation or the preview entry points.

[UpdateBuildRow](../../Shared/InstallerKitUI/Sources/UpdateBuildRow.swift)
and [UpdateChangeLink](../../Shared/InstallerKitUI/Sources/UpdateChangeLink.swift)
each measured 22 lines and got their own files. The ten-line history link
and nine-line workflow row stayed beside their parents. Several callers
use the short commit row, notice and check button, so they remain shared.

[Review #601](https://github.com/kyleve/Stuff/pull/601) records 13 passing
Installer behavior tests and five passing image tests on iPhone 17. The
images cover the page, browser, build detail, history and failure card.

## Capture fixtures have layout behavior of their own

Moving preview setup into a child can change when a fixture is created or
where a measurement sees its frame. [SnapshotCase](../../Shared/SnapshotKit/Sources/SnapshotCase.swift)
kept lazy construction, trait application and capture readiness. Its
16-line frame lives in the same file. The grid still measures each image.
The seven-line accessibility button carries its action, label, padding
and frame. The 13-line [native bar fixture](../../Shared/SnapshotKitTesting/Tests/SnapshotImageRenderingTests.swift)
stays with the tests that need a real tab bar, navigation stack and scroller.

[Review #606](https://github.com/kyleve/Stuff/pull/606) records passing
SnapshotKit, accessibility, native rendering and large capture tests.
All ten additional grid placement, wrapping and reference image round-trip
checks passed on iPhone 18 Pro.

## Drawing, launch and the catalog

Flyover can name its [39-line connector](../../Shared/Flyover/Sources/FlyoverConnector.swift)
while keeping the drawing callback where it receives a graphics context.
Fit All, Reset All and Render Preview stay beside their parents. The control
bar and overview remain available to the snapshot tests.

[LifecycleContainer](../../Shared/LifecycleKitUI/Sources/LifecycleContainer.swift)
can prepare a destination behind a launch screen. Recreating it when the
screen clears would discard that preparation. The destination stays mounted
through the reveal. Broadway's catalog similarly keeps its eight-line home
view beside the app, and its [scroll fixture](../../Shared/Broadway/BroadwayUI/Tests/BScrollPositionTests.swift)
keeps the six-line target rows with the test.

[Review #609](https://github.com/kyleve/Stuff/pull/609) records passing
Flyover canvas, connector geometry and image checks, the Broadway scroll
test and LifecycleKitUI tests. The catalog had no rendering test. Launching
it on the iPhone 17 Pro simulator showed the title and theater masks.

No shared-module work remains. See the [merge measurements](README.md#implementation-audit)
for the repository totals.
