# RegionViewer

A thin standalone app that hosts the **WhereUI** `RegionMapView` developer tool.
You can inspect the bundled region geometry on a real map outside the full **Where** app.
Built primarily for **Mac Catalyst** (it also runs on iPhone/iPad).
It is a precursor surface for expanding the number and quality of regions the app supports.

## What it shows

The same screen as the in-app **developer overlay → Region map** entry:

- A segmented control chooses the boundary product.
  - **Display** opens by default and draws the cartographic shorelines used in region cards.
  - **Tracking** loads all 77 loggable regions into a `RegionAttributor` and draws the boundaries used for GPS attribution. Compare Long Island Sound or the Strait of Georgia in both modes to see where water counts toward a region.
- `MapPolygon` overlays tinted by `RegionStyle` for known regions and a stable per-title color for unmapped source features.
- A camera framed to the shown geometry, and a filterable legend that narrows the map to a single feature (keeping the dense geometry responsive).

## Running it

The app is a Tuist target (`com.stuff.regionviewer`).
Build and run from the generated Xcode project, or from the CLI:

```bash
./xcode --no-open
mise exec -- tuist xcodebuild build -workspace StuffApps.xcworkspace -scheme RegionViewer \
  -destination 'generic/platform=macOS,variant=Mac Catalyst'
```

(Builds, like the rest of the project, are **macOS-only** — see the root [`AGENTS.md`](../../../../AGENTS.md).)

### Build it with an SDK that matches your macOS

As the only Mac Catalyst target, RegionViewer is sensitive to a build-SDK-vs-running-OS skew that the iOS-only targets never hit.
**Build it with an Xcode whose SDK matches the macOS you will run it on** (e.g. Xcode 26.x → macOS SDK 26.x on macOS 26).
If you build with a *newer* Xcode (say a beta one OS ahead), launch fails with a `dyld` error like:

```
dyld: Symbol not found: _UIFontTextStyleCallout
  Referenced from: …/RegionViewer.app/Contents/MacOS/RegionViewer.debug.dylib
  Expected in:     …/AppKit.framework/Versions/C/AppKit
```

It is not a code or project-config problem.
The newer Catalyst SDK records some UIKit font symbols (`_UIFontTextStyleCallout`, `_NSFontAttributeName`, `UIFont`, `_UIFontWeightRegular`) as re-exported through AppKit, but the older OS's AppKit does not vend them yet.
Fixes:

- Running from the **Xcode GUI**: open the project in the matching stable Xcode (the GUI uses its *own* bundled SDK, regardless of `xcode-select`).
- Running CLI builds (`tuist` / `./xcode`): point the command-line tools at it — `sudo xcode-select -s /Applications/Xcode.app`.

[CircleCI’s iOS workers](../../../../Tools/README.md#native-handoff-on-circleci) build RegionViewer for the iOS simulator. An edit isolated to this app can use `Stuff-iOS-Apps` without any test bundle.
They never launch RegionViewer on Mac Catalyst, so this SDK mismatch does not affect validation.

## How it works

`RegionViewerApp` is a `@main App` with a `WindowGroup { NavigationStack { RegionMapView() } }`.
It has **no** `WhereSession`, SwiftData store, or App Group.
`RegionMapView` reads bundled outlines through `RegionGeometryCatalog`. All bundled boundaries use Tiny Well-Known Binary. The map draws interior holes and adjusts coastline detail to the current zoom. Zoom in to inspect small islands or choose a region in the legend. [RegionKit data and sources](../RegionKit/README.md#bundled-data)
