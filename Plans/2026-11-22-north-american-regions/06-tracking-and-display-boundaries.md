# 06. Count a ferry crossing and still draw the coast

- Status: complete
- Depends on [05. Countries as parents](05-country-parents.md).
- Delivers [R-06 and R-07](README.md#requirements) for S-01, S-03 and S-04. This step covered US tracking under R-08. [Plan 07](07-tracking-accuracy.md) completed R-08 across sources.

## Summary

Drawing jurisdictional waters as land hid the coast, but excluding those waters from tracking would lose valid visits.

1. **Count GPS fixes in water assigned to the jurisdiction.** A ferry passenger can still earn a New York day.
2. **Draw the shoreline separately so Long Island stays recognizable on cards and maps.**

## Where the ferry crosses the map

In the [forecast card](https://github.com/kyleve/Stuff/pull/563#discussion_r4700193764) and [full map](https://github.com/kyleve/Stuff/pull/563#discussion_r4700250594), the New York fill obscured Long Island’s shoreline. The polygon was doing its job for GPS. New York includes water north of Port Jefferson in the Census tracking data. The old 2010 artwork and the 2025 Census shoreline both leave that water clear.

The owner chose to keep the ferry passenger’s New York credit and restore the coast in the artwork. British Columbia has the same distinction in the Strait of Georgia. [Q-06 and Q-07](README.md#questions-and-resolutions) record the choices about water and accuracy.

## Boundary products

The [developer map snapshot](../../Where/WhereUI/SnapshotTests/RegionMapViewSnapshotTests.swift) holds the camera fixed over Long Island Sound. In the top panel the purple fill follows the island. In the bottom panel it extends north across the assigned water.

<img src="../../Where/WhereUI/SnapshotTests/__Snapshots__/RegionMapViewSnapshotTests/regionMap.LongIslandSound_iPhone.png" width="300" alt="The same section of Long Island Sound. Display leaves the water clear above the shore. Tracking fills New York’s share of the Sound.">

| Coverage | Tracking, including assigned water | Display |
| --- | --- | --- |
| 52 US jurisdictions | [2026 Census TIGER/Line STATE](https://www2.census.gov/geo/tiger/TIGER2026/STATE/) | [2025 Census cartographic states](https://www2.census.gov/geo/tiger/GENZ2025/shp/cb_2025_us_state_500k.zip) at the published 1:500,000 detail |
| 13 Canadian provinces and territories | [2026 Statistics Canada digital boundaries](https://geo.statcan.gc.ca/geo_wa/rest/services/2026/Digital_boundary_files/MapServer/0) | [2026 detailed cartographic boundaries](https://geo.statcan.gc.ca/geo_wa/rest/services/2026/Cartographic_boundary_files/MapServer/0) with 45 m simplification |

The US products can advance independently, so the updater joins by postal code even when names differ. Both inventories must contain the expected 56 units before filtering to 52. The Canadian products share a census year. The updater checks their 13 province identifiers and dated feature IDs. It verifies each product against its own geometry because even island counts can differ. The EU uses the same undated hand-drawn file twice. [RegionDataSource](../../Where/RegionKit/Sources/RegionDataSource.swift) credits each region and purpose once across five source entries.

The two display layers come from different release years. The publisher notes describe the US cartographic series and the Canadian release used here. [Census cartographic product description](https://www2.census.gov/geo/tiger/GENZ2025/description.pdf) · [Statistics Canada release](https://www150.statcan.gc.ca/n1/daily-quotidien/261118/dq261118f-eng.htm)

The [land and water tests](../../Where/RegionKit/Tests/NorthAmericanRegionTests.swift) offer New York, British Columbia and Ontario to both lookups. Lake Simcoe shows why a shoreline cannot promise to exclude every inland lake.

| Place and coordinate (latitude, longitude) | GPS credit | Display contains the point |
| --- | --- | --- |
| Port Jefferson (40.946, −73.067) | New York | Yes |
| Long Island Sound (40.998, −73.066) | New York | No |
| Vancouver (49.2827, −123.1207) | British Columbia | Yes |
| Strait of Georgia (49.28, −123.65) | British Columbia | No |
| Lake Simcoe (44.47, −79.35) | Ontario | Yes |
| Lake Ontario (43.60, −79.40) | Other | No |

## Which file each caller opens

The merged paths below follow a North American subdivision from the maintainer’s converter to the offline app. Both products share a catalog ID. Only tracking goes through the displacement check.

```mermaid
flowchart TD
    A["Administrative boundaries"] --> B["Restore shared edges and certify the encoded file"]
    C["Cartographic shorelines"] --> D["Keep detail needed at map zoom"]
    B --> E["Bundled tracking file"]
    D --> F["Bundled display file"]
    E --> G["RegionAttributor"]
    G --> H["One GPS result, distance and confidence"]
    G --> I["Developer map in Tracking mode"]
    F --> J["RegionGeometryCatalog"]
    J --> K["Card outlines and location dots"]
    J --> L["Developer map in Display mode"]
```

[RegionAttributor](../../Where/RegionKit/Sources/RegionAttributor.swift) loads tracking files for the requested set. Recording, distance, live confidence, planned stays and saved-coordinate reports all use that geography. Re-reading GPS can change a result on water or near a restored edge. Explicit corrections keep precedence.

[RegionGeometryCatalog](../../Where/RegionKit/Sources/RegionGeometryCatalog.swift) gives a card its own region’s display outlines. An offshore observation can count even if a land mask hides its dot. The batch display lookup uses the same polygons for outlines and containment. It ignores Other and repeated requests, keeps first-match order and assigns distinct outline IDs. A broken drawing never substitutes a tracking file. Decorative artwork can disappear on a release build, while a whole-map load can report the error. [Geometry tests](../../Where/RegionKit/Tests/RegionGeometryCatalogTests.swift) cover these paths.

At the #563 merge the picker used that batch lookup. A tap in uncovered water left the selection unchanged. [PR #569](https://github.com/kyleve/Stuff/pull/569) subsequently replaced the primary map picker with country browsing and search. The [developer map](../../Where/WhereUI/Sources/Developer/RegionMapView.swift) and [standalone viewer](../../Where/RegionViewer/README.md) still open on Display and can show the tracking outlines from a loaded tracker. The two panels above remain a useful regression check.

## US tracking accuracy

An area-based simplifier can remove a narrow bend without changing much area. At the Texas–Louisiana bend (31.094584, −93.553852), even a 50 m cap let the edge move about 30 m from a publisher vertex. The 25 m candidate retained the vertex on both sides. A nearby fix at (31.097843, −93.558908) now credits Texas even with Louisiana first.

Both November 25 trials kept the original 130 parts and two holes across all 52 jurisdictions. These are uncompressed Tiny Well-Known Binary (TWKB) sizes.

| Tested cap | Vertices | Bytes | Verified upper bound |
| --- | ---: | ---: | ---: |
| 50 m | 93,552 | 532,149 | 48.93 m |
| 25 m, selected | 128,444 | 708,466 | 24.00 m |

The tighter cap cost 176,317 bytes. In an optimized Mac benchmark, containment and distance across 2,000 synthetic California and New York points averaged 0.77 µs per point at 50 m and 0.88 µs at 25 m. The owner chose the extra detail after comparing both trials. The limit covers conversion error along the entire boundary in both directions. Phone accuracy and source survey precision remain separate. [Plan 07](07-tracking-accuracy.md) explains how the updater proves this on the encoded files.

## Why Canada kept more detail for display

At 120 and 390 pixels, Canadian silhouettes including Vancouver Island looked similar with 45 m and 180 m simplification. Both kept all parts and holes. Zooming in exposed what the counts missed. The coarser trial filled part of a New Brunswick waterway, cut short a Prince Edward Island inlet and lost Nova Scotia tidal detail. Sampled shifts reached 5.63 km, 1.69 km and 1.15 km respectively. The team retained the 45 m display files byte for byte.

For tracking, early Canadian trials at 5, 15 and 45 m dropped successively more vertices. At 45 m the sampled shift reached 139.62 m. The first paired release kept publisher detail. A shared seam repair removed six near-duplicate Ontario vertices within a 2 cm tolerance. Independent checks measured at most 8.34 mm of displacement there. The other twelve subdivisions retained their coordinates. All 1,989 province and transect checks preserved distances and 100 m confidence classifications. Plan 07 later reduced the size with a proven bound.

## Execution evidence

After review at `03b6c5bca`, `16101223f` restored and verified US edges. [`2c0003f67`](https://github.com/kyleve/Stuff/commit/2c0003f670f2690a988365cc1cfb750d2d9adbf4) adopted both products on [PR #563](https://github.com/kyleve/Stuff/pull/563). The format-3 figures below describe this intermediate revision. [Format 4](07-tracking-accuracy.md#execution-evidence) changed only Canadian tracking among the geometry files.

| Format-3 geometry bytes | Tracking | Display |
| --- | ---: | ---: |
| US | 708,466 | 1,541,053 |
| Canada | 920,589 | 13,350,653 |
| EU, one shared file | 562 | 562 |
| Total by purpose | 1,629,617 | 14,892,268 |

Counting the EU once gives 131 files and 16,521,323 bytes, up from 13,787,008. The three defaults read 26,372 bytes, up from 20,294. A New York card read 23,573 bytes, previously 5,643. Over 31 fresh Mac processes per version, median read and decode rose from 0.34 to 1.12 ms.

A fresh debug iPhone 17 Pro simulator process built the default tracker in 4.39 ms and loaded the rest in 65.26 ms. [Plan 05](05-country-parents.md) measured 3.6 ms and 540 ms respectively. The new card took 2.14 ms and the full display map took 677.48 ms.

### Checks on sources, bundles and interaction

- A refresh using 47 pinned downloads, offline replay and adoption produced identical files. All 193 probe locations agreed with the sources for each purpose. All 52 US files matched the selected prototype. The encoded US maximum upper bound was 24.000 m including rounding. A second continuous check bounded it below 23.998 m. Regressions covered missed bends, both owners of a shared edge, islands, holes and rounding.
- Ruby passed 16 tests with 343 assertions. All 11 Python GIS tests passed. Five iOS bundles recorded 1,799 passes and two optional fixture skips. The final credits and isolated timing run passed 41 tests. Formatting, localization, architecture, web and Python lint and guidance checks passed.
- Live taps on an iPhone 17 Pro Max simulator selected and cleared land. Pacific and Sound taps left the selection alone, including an empty selection. Switching the developer overlay initially reset the camera after a gesture. Keeping the map mounted preserved zoom and selection at the same street labels. Round joins also removed spikes at sharp coastline bends without changing the underlying points.
- Review updated 61 images including the forecast and AX5 Locations cards. With recording disabled, all 73 WhereUI snapshot tests passed across 65 suites. The app, widget, share extension and simulator and Catalyst viewers packaged the verified files. The signed IPA at this revision also matched the manifest and 131 files in its app and extensions.

## Resume point

The paired design is complete. Use the [current updater](../../Where/RegionKit/README.md#regenerating) for new releases. Replaying this particular format-3 experiment requires its matching checkout. The [final release record](07-tracking-accuracy.md) covers the replacement Canadian files and the merge.
