# RegionKit

The geometry and region-lookup engine behind the Where app. Given a WGS84
`Coordinate`, RegionKit answers *which `Region` is it in?* — backed by bundled
WGS84 polygons loaded **on demand, per region**. It uses Swift and Foundation
(no SwiftUI, UIKit, SwiftData, or CoreLocation), so it can be reused and
unit-tested in isolation.

RegionKit is the lowest layer of the Where feature: `WhereCore` (and, through
it, `WhereUI`, the widgets, and the RegionViewer) depend on RegionKit and call
into it for lookup. RegionKit depends only on
[`PeriscopeCore`](../../../Shared/Periscope/PeriscopeCore) for logging.

## What you get

- **`Region`** — a `Hashable`/`Codable` value type wrapping a stable string id
  (`rawValue`, e.g. `"us-CA"`, `"ca-ON"`), with a `localizedName`. It is **not**
  a hardcoded enum: the set of *available* regions is data (see `RegionCatalog`).
  Conveniences (`.california`, `.newYork`, `.ontario`, `.france`, `.other`)
  read naturally at call sites. `.other` is the catch-all sentinel (no geometry).
  (Day-count *ranking* lives in `WhereCore`, not here.)
- **`RegionCatalog`** reads all geographic nodes from the bundled `regions.json`.
  Use `node(for:)` for a loggable region or `node(id:)` for any node. A node has a
  jurisdiction `kind`, localized name and optional loggable `region`. Use
  `RegionCatalog.Node.ID.unitedStates` and `.canada` to identify the grouping country
  nodes. Each US or Canadian subdivision carries its parent ID and a pair of
  boundaries.
  `parent(of:)` and `children(of:)` look up its immediate relatives entirely in
  memory. `all` and `entries` preserve the manifest order of loggable regions.
  `subdivisions(for: locale)` returns Canada’s provinces and territories when
  the locale’s region is Canada and the 50 US states otherwise, in manifest order.
- **`Coordinate`** — a plain WGS84 latitude/longitude value type (no
  CoreLocation), plus geometry primitives `GeoPolygon`, `BoundingBox`, and the
  antimeridian-aware `LongitudeSpan`.
- **`RegionAttributor`** / **`RegionAttributing`** — `region(at:)` maps a
  coordinate to its `Region` (bounding-box pre-pass, then an even-odd ray-cast),
  and `distanceToBoundary` measures nearness to a named region's edge. Caller
  order determines which tracked region wins where publishers' polygons overlap.
  `matchWithBoundaryDistance(at:)` also checks an earlier region's edge when
  crossing it could change the winner. An attributor loads the files for its
  tracked set, including water assigned to each jurisdiction. `.all` covers all 77 available regions. `.shared` tracks
  California and New York.
- **`RegionArtwork.load(for:)`** supplies ordered rings and the projection for
  a requested region, frame and resolution. Cancellation throws `CancellationError`.
  Renderers cache their own successful paths and projections.
  See [precomputed artwork](#precomputed-artwork) for regeneration.
- **`RegionGeometryCatalog`** supplies original shoreline geometry for rendering.
  `displayOutlines(for:)` loads one region on demand.
  The developer map draws the outlines from `try await displayGeometry(for:)`.
  The returned geometry also supports coordinate lookup with `region(containing:)`.
  Uncovered water returns `nil`. Input order decides overlaps.
  The developer map can call `trackingOutlines(for: attributor)` to inspect
  the polygons used by a loaded tracker. Consumers choose screen-size
  simplification through `RegionGeometrySimplifier`.
- **`RegionDataSource.all`** lists each boundary product, its publisher,
  licence, fidelity, covered regions and use. Settings → About renders these
  credits. Three inland European countries share one file across both purposes.
- **`RegionLog`** — RegionKit's Periscope logging facade: one `"RegionKit"`
  root scope with a typed `LogEvent` per collaborator (`RegionAttributor`,
  `RegionCatalog`, `RegionGeometryCatalog`), emitted into the process-wide
  `Periscope.shared` system. The bundled-data loads are also timed as budgeted
  spans — the manifest decode, the full polygon load, and each region's geometry
  on its own — so a slow attributor build can be traced to the region
  responsible.
  Load failures carry restricted `LogError` snapshots from the original error.
  The region load fault includes the region’s external ID. Diagnostic export applies the snapshot’s field controls.

## Installation

`RegionKit` is a local SPM library in this repo (`Apple/Apps/Where/RegionKit`). Add it to a
target's dependencies in [`Package.swift`](../../../../Package.swift):

```swift
.target(name: "YourModule", dependencies: [.target(name: "RegionKit")])
```

## Quick start

```swift
import RegionKit

let region = RegionAttributor.shared.region(at: Coordinate(latitude: 37.77, longitude: -122.42))
// -> .california
print(region.localizedName) // "California"
```

## Bundled data

[Regions/](Sources/Resources/Regions) contains one directory for each of the 77 loggable IDs.
The catalog references 151 original boundaries and 234 smaller drawings. The
52 US jurisdictions, 13 Canadian subdivisions and 12 European countries use
the same layout.

```text
Sources/Resources/
  regions.json
  Regions/us-CA/
    tracking.twkb
    display/
      full.twkb
      medium.twkb
      small.twkb
      micro.twkb
```

Austria, Luxembourg and Switzerland use the same original boundary for both
purposes. Their tracking descriptors point to `display/full.twkb`, saving a
second copy. Only grouping nodes and Other have no directory.

Canada and the US have catalog nodes for looking up each subdivision’s parent.
Users can track individual subdivisions and European countries.

Where embeds `RegionKit.framework` once under the app’s `Frameworks` directory.
The app, widget, and share extension load the catalog and geometry from that
framework through `Bundle.module`. `PeriscopeCore` and `JournalKit` are also
shared frameworks so records produced inside RegionKit use each process’s
existing logging state.

### `regions.json` — the catalog manifest

The ordered array has one entry per geographic node. This excerpt omits the artwork frames.

```json
{ "id": "us-CA", "name": "California", "kind": "state", "isLoggable": true,
  "parentID": "united-states", "localizationKey": "region.california",
  "geometry": {
    "tracking": { "file": "us-CA/tracking.twkb", "product": "censusTIGER", "year": 2026 },
    "display": { "file": "us-CA/display/full.twkb", "product": "censusCartographic", "year": 2025 }
  } }
```

- `id` — a stable data identifier, never shown to the user. US states are
  `us-<USPS>` (`us-CA`, `us-NY`, …). Canadian subdivisions use `ca-<postal code>`. Grouping countries retain their slugs. European choices use stable lowercase codes such as `gb` and `fr`. The `other` catch-all isn't in the manifest — it's a
  sentinel with no geometry.
- `name` — the English display name (the `localizedName` fallback).
- `localizationKey` — optional. When present, `localizedName` resolves it from
  `Localizable.xcstrings` (`bundle: .module`), then tries the system country name for trackable countries, then `name`. Only
  the handful with existing translations carry one. (Dynamic ids mean names are
  data, so region names lose static string-catalog extraction — a deliberate
  trade-off.)
- `kind` classifies the jurisdiction as `state`, `federalDistrict`, `territory`,
  `province` or `country`.
- `parentID` optionally names the immediate parent by its stable ID. A root
  omits this field. Parents may occur anywhere in the manifest. The loader
  rejects unresolved parents, duplicate IDs and cycles.
- `isLoggable` controls whether the node appears in tracking choices and can
  construct a validated `Region`. The independent bare-string `Codable`
  representation preserves stored IDs across catalog changes.
- Each `geometry` descriptor identifies its file relative to `Regions/`, source product and vintage. Only grouping countries omit geometry.
  To find their children, use the catalog’s index of `parentID` values.
- Array order fixes the order of available regions and the day-count ranking
  tiebreak. WhereCore also uses it to order its tracked set for GPS attribution.

### Per-region geometry

Add alternate search names to [aliases.json](Tools/aliases.json) by stable region ID and rerun the generator. It copies aliases into the bundled manifest alongside the name. Pickers and Shortcuts also match the displayed name, the English name and exact country codes.

Each original file holds a 2D MultiPolygon in [Tiny Well-Known Binary](https://github.com/TWKB/Specification/blob/master/twkb.md). Its integer deltas preserve all seven decimal places of the normalized GeoJSON, including every island and interior ring. Tracking files serve GPS attribution, distance and confidence. Display files serve artwork, projected dots and map overlays. A fix north of Port Jefferson in Long Island Sound can count toward New York while falling outside its displayed shoreline. A Toronto fix matches Ontario when the user tracks it. Otherwise the tracked attributor returns `.other`, and a full-catalog lookup can still identify Ontario.

### Precomputed artwork

Cards use `medium` for watermarks, `small` for stamps and `micro` for repeated
borders. Pickers reuse `small` except for Hawaii, which has a closer
`small-main-islands.twkb`. Portugal and Spain also have `medium-wide.twkb`
for visits outside their preferred frames. The interactive map still needs
zoom-dependent detail and simplifies visible components of the original geometry.
Tracking, distances and map hit testing always use the applicable original file.

Each smaller file is a standard TWKB MultiPolygon with the same coordinate
precision as the full display file. Simplification can omit islands or extreme
vertices. To keep visit dots aligned, each node's `artwork` groups file stems
that share the same projection before simplification. The center longitude,
midpoint latitude, width and height are in degrees. Longitude wraps at the
antimeridian. Swift reads only the requested drawing. An explicit `.full`
request uses the original display polygons and their holes, with the preferred
extent for Portugal and Spain.

A missing file, corrupt polygon, invalid frame or duplicate size is an export
error. On request, RegionKit logs a fault with restricted details and asserts
in debug. Release builds omit just that decoration. An unavailable wide frame
leaves the ordinary stamp, search and tracking usable.

The [offline builder](Tools/bundle/) writes original boundaries in a fresh
directory. It reads the staged display files to [frame and simplify each
view](Tools/bundle/_artwork.py) and records their extents in the index. It
checks the required sizes for each region, the exact file inventory and the
encoded polygons before any installation. The app build packages these files
without running the generator.

For distribution, publish the artwork and boundary inputs together. Update the
pinned European download URL to a revision containing both. Verify access to
the release, catalog and linked country directories while signed out.

### Regenerating

Run [`./regions`](regions) from this module. A bare invocation shows help.
`check` rebuilds in temporary storage and compares every generated path and byte.
`generate` installs only `Regions/` and `regions.json`. Run it after editing
aliases or fixed artwork, then review the diff. Both actions need only Python
3.9 or newer and the checked-in [North American release](Tools/source/release)
and [European inputs](Tools/source/europe).

```sh
cd Apple/Apps/Where/RegionKit
./regions generate
./regions check
```

### Updating North America

Only `north-america refresh` downloads US and Canadian inputs. Retain
`~/.cache/regionkit-boundaries` for replay. An optional `--cache DIR` names
the exact cache directory. Use separate cache and output directories outside
RegionKit. Paths are relative to the calling directory. Choose a new output
directory each time.

From the repository root, install the [GIS wheels](Tools/requirements-boundaries.txt)
in an isolated Python 3.12 environment. To replay an existing lock use its exact
Python patch and native library versions. Both conversion commands use the
`python3` on `PATH`.

```sh
work="$(mktemp -d)"
venv="$work/gis"
mise exec python@3.12 -- python -m venv "$venv"
cd Apple/Apps/Where/RegionKit
"$venv/bin/python" -m pip install --only-binary=:all: -r Tools/requirements-boundaries.txt
PATH="$venv/bin:$PATH" ./regions north-america refresh \
    --us-year 2026 --us-display-year 2025 --ca-year 2026 --output "$work/candidate"
PATH="$venv/bin:$PATH" ./regions north-america replay \
    "$work/candidate/sources.lock.json" --output "$work/replay"
diff -qr "$work/candidate" "$work/replay"
```

Release locks use format 4. The two US products have independent vintage flags.
Both Canadian products use `--ca-year`. To upgrade an older release, refresh
with all three years. The checkout that published an older lock can replay it.

Refresh checks the publisher inventory and prints changed pins for previously
adopted URLs. Replay reads exclusively from the verified download cache. Both
write to a new directory. Inspect `report.json` for component counts, source and
candidate classifications, and the displacement bounds under `trackingAccuracy`.
`bundle-report.json` lists shipped bytes by boundary role, artwork totals and the default tracking files.

Every generated tracking boundary must stay within **25 m** of its original
publisher geometry, in both directions along the entire boundary. The updater
starts with a 180 m area-based simplification and restores source vertices on
edges that exceed its 24 m working threshold. Both owners of a shared edge
retain the same vertices. The verifier follows every island and hole in the
decoded TWKB back to the original coordinates, accounting for rounding and
source repairs. The report binds the publisher inputs and encoded tracking
files by SHA-256. Review the bounds and any repairs
before adoption. The cap measures error introduced by conversion. Source survey
precision and the device’s reported GPS accuracy are separate quantities.

After reviewing the candidate, install it from RegionKit.

```sh
./regions north-america adopt "$work/candidate"
./regions check
```

Adoption copies the four release files, verifies them and rebuilds using
today’s aliases and European inputs. The result must match the reviewed
candidate. If even one alias changed, replay the candidate lock into a fresh
directory with the original downloads and review it again. Resolve unexpected
publisher changes before refreshing. The last good release remains installed
when validation fails.

### Recovering an interrupted installation

If a command reports pending work, run `./regions recover`. This installs the
whole verified set saved in `.region-adoption`, including the source release
for adoption. It needs neither the original candidate nor the current generator.
If interrupted again, repeat `recover`. A second run after success does nothing.
Rerun any blocked command separately.

Keep a damaged journal intact until you can restore a matching verified copy.
Deleting it can lose the only copy of a boundary release mid-install. Finish
recovery before switching branches. Cooperating commands lock `regions`.
Other readers can see individual replacements during installation.

### Source data (not bundled)

- **US tracking.** The 2026 Census TIGER/Line STATE archive defines state and equivalent boundaries, including assigned water. The updater checks all 56 source IDs and ships the existing 52 jurisdictions. [TIGER/Line STATE](https://www2.census.gov/geo/tiger/TIGER2026/STATE/)
- **US display.** The independently published 2025 Census 1:500,000 cartographic file supplies a generalized shoreline. RegionKit retains the publisher’s detail. Both Census products are public domain. [Cartographic state boundaries](https://www2.census.gov/geo/tiger/GENZ2025/shp/cb_2025_us_state_500k.zip)
- **Canadian tracking.** Statistics Canada’s 2026 digital province and territory boundaries include assigned coastal water. The updater requests each WGS84 feature at full precision, checks its ring and vertex counts against the native-coordinate response and applies the common displacement cap. [Digital boundaries](https://geo.statcan.gc.ca/geo_wa/rest/services/2026/Digital_boundary_files/MapServer/0)
- **Canadian display.** Statistics Canada’s 2026 detailed cartographic boundaries represent land and coastal islands. The 45 m area-based simplification preserves narrow Maritime waterways that disappeared at 180 m. Inland water coverage varies by product and lake. Contains information adapted from Statistics Canada under the Open Government Licence – Canada. [Cartographic boundaries](https://geo.statcan.gc.ca/geo_wa/rest/services/2026/Cartographic_boundary_files/MapServer/0), [Canadian licence](https://open.canada.ca/en/open-government-licence-canada)
- **European countries.** © OpenStreetMap contributors via Overture Maps Foundation. The [ODbL release](Tools/source/europe/README.md) uses territorial areas for tracking and land for display. Exact source coverage retains overlapping claims. Caller order breaks ties. See [refresh and replay](Tools/EUROPE.md).

## Adding a region

Map the publisher ID to a stable app ID in the source adapter. Set membership in [the release format](Tools/release_format.py) and update [app credit](Sources/RegionDataSource.swift). The [North American converter](Tools/gis/north_america.py) sorts subdivisions by name within each country. The catalog preserves their tracking order. For Europe, set the order explicitly in `EUROPE_IDS`. Assign the node's immediate parent, jurisdiction kind, tracking eligibility and both source products. Verify a known interior location, add the applicable membership check and update the compatibility gates before shipping a new writable ID. RegionKit resolves a display name from the optional localization key, the system country name for trackable countries, or the English manifest name.

When adding a publisher source, pass its original coordinates and pinned input hashes to the shared tracking converter. Require an accuracy result for every encoded tracking region from that source. Display uses the cartographic detail appropriate to the app’s maps and artwork. Keep resource directories independent of grouping ancestry.

## Testing

Swift Testing in [`Tests/`](Tests), hosted in `StuffTestHost` (so
`Bundle.module` resolves the generated files at runtime). Attribution, geometry
(point-in-polygon, bounding box, longitude span), and the geometry catalog are
covered here. Internal types (`GeoJSON`, `GeoPolygon`, `RegionPolygons`) are
reached via `@testable import RegionKit`.

The binary reader and writer are exercised with a shared, hand-checked delta stream and malformed inputs. The source-format tests verify membership, shape completeness and projection. The release CLI tests cover offline rebuild, drift and interrupted adoption.

From the repository root, run the first two checks with standard Python.
For conversion tests, use the virtual environment above. Swift consumer
tests run on the simulator.

```sh
mise exec -- python3 -B -m Tools.Testing.tool_tests --group RegionKit
mise exec -- ./Apple/Apps/Where/RegionKit/regions check
mise exec -- "$venv/bin/python" -B -m Tools.Testing.run_unittests Apple/Apps/Where/RegionKit/Tools/Tests/GIS
./test RegionKitTests
```
