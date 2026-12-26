# 02. Rebuild an offline catalog from dated publisher files

- Status: complete
- Depends on [01](01-region-hierarchy.md) for the manifest and catalog checks.
- Covers [R-03 and R-04](README.md#requirements) for S-01 and S-03 within the [offline and coverage limits](README.md#scope-boundaries).

## Summary

A publisher can replace a boundary file under the same date, and the old updater could erase working data before detecting a problem.

1. **Reproduce an offline catalog from pinned inputs and inspect what changed.**
2. **Keep the installed catalog intact when a candidate fails validation.**

## Why fetching and installation are separate

A publisher can replace a download without changing its year. A maintainer needs to see which bytes changed, reproduce the previous result and reject a bad candidate without losing the installed catalog. The old Ruby generator removed live geometry before finishing its input checks. The replacement separates fetching, comparison and installation.

The first candidate included both country outlines. [Plan 04](04-country-geometry.md) removed them. [Plan 06](06-tracking-and-display-boundaries.md) split each subdivision into two products and [plan 07](07-tracking-accuracy.md) added the final accuracy requirement. Use the [current commands and dependency pins](../../Where/RegionKit/README.md#regenerating) for a new release.

## Which operation a maintainer needs

The [Ruby entry point](../../Where/RegionKit/Tools/generate-regions.rb) owns the generated resources. The installed app needs neither a network connection nor the conversion tools.

| Goal | What the command does |
| --- | --- |
| Check a checkout | `--check` regenerates from tracked normalized inputs and compares owned output offline. Ruby alone suffices. With no arguments the tool writes that output. |
| Evaluate new data | `--refresh` takes explicit years, downloads into an external cache and reports changed pins. Today the two US products take separate years and both Canadian products share one. |
| Repeat the conversion | `--replay` reads a lock and checks cached publisher bytes by digest. Both conversion modes use the pinned Python environment and write a new candidate directory. Compare the trees before installation. |
| Install a reviewed candidate | `--adopt` verifies the candidate and installs its normalized data, pins, report and generated resources together. Run `--check` afterwards. |

[Release installation](../../Where/RegionKit/Tools/region_release.rb) serializes writes. It records a complete verified replacement in a journal before changing destinations. After an interruption, rerun the no-argument command to finish offline and check the result. If validation rejects input, retain the installed release, investigate the reported ID or digest and rebuild in a fresh directory. Replay an old lock with the checkout that produced it. A new format needs a fresh conversion.

The [Ruby generator tests](../../Tools/Tests/generate_regions_test.rb), [release tests](../../Tools/Tests/region_release_test.rb) and [Python fixtures](../../Where/RegionKit/Tools/Tests) cover reproduction and failures including bad cache data, changed membership and interrupted adoption. The first implementation exercised rollback and recovery through the public command and had five offline adapter tests.

## How the first release mapped the publishers

The [2026 Census STATE archive](https://www2.census.gov/geo/tiger/TIGER2026/STATE/) supplied 56 NAD83 records. Postal codes preserved existing IDs. All 56 contributed to the original US outline, formed by combining their polygons and removing shared internal borders. Only 52 had separate choices. American Samoa, Guam, the Northern Mariana Islands and the US Virgin Islands contributed only to that temporary outline. The archive SHA-256 was `2e17ea40dff3e00163eec87a26efa0b0ff7e8fe364a191bf1a7754dcb49ea326`. [Census series metadata](https://catalog.data.gov/dataset/series-information-for-state-and-equivalent-entities-national-tiger-line-shapefiles-curren)

[Statistics Canada’s 2026 cartographic layer](https://geo.statcan.gc.ca/geo_wa/rest/services/2026/Cartographic_boundary_files/MapServer/0) supplied mainland and coastal islands. The service returned each feature in WGS84 from its native EPSG:3347 coordinates. The converter maps the stable province identifier (`PRUID`) to a postal code such as ON. Using the [publisher’s abbreviation](https://www150.statcan.gc.ca/n1/pub/92-160-g/2026001/tbl/tbl_4.1-eng.htm) would have produced values such as `Ont.` in those IDs. The dated feature identifier (`DGUID`) records provenance.

The service returned all 13 IDs. Prince Edward Island alone had 111 polygon parts. [Prince Edward Island query](https://geo.statcan.gc.ca/geo_wa/rest/services/2026/Cartographic_boundary_files/MapServer/0/query?where=PRUID%3D%2711%27&outFields=PRUID%2CPRENAME&returnGeometry=true&outSR=4326&f=geojson)

The app credits Statistics Canada under the [Open Government Licence – Canada](https://open.canada.ca/en/open-government-licence-canada). [Canadian service terms](https://geo.statcan.gc.ca/geo_wa/rest/services/2026/Cartographic_boundary_files/MapServer/info/iteminfo?f=pjson)

The [converter](../../Where/RegionKit/Tools/convert_boundaries.py) uses PyShp for Census input, Shapely and GEOS for topology, and pyproj and PROJ for projection. The lock pins the toolchain and projection database. It also pins the Canadian service responses because the publisher controls that conversion. Two independent acquisitions of the first candidate matched all 17 input hashes across 298,861,381 bytes.

## Why the first candidate kept so much Canadian detail

A 180 m simplification shifted a sampled New Brunswick coast by 5.63 km. At 360 m an island disappeared. Mixing settings across neighbors broke their shared edges. The team therefore used 45 m across Canada and 180 m across the US. These settings controlled simplification. They gave no maximum error guarantee. The measured shifts reached 195.79 m in New Brunswick and 371.68 m in DC.

The publishers also disagree before conversion. Samples along the 49th parallel, Alaska–Yukon and Niagara found five overlapping probes at Alaska–Yukon and ten gaps between New York’s river boundary and the Canadian shoreline. All 184 classifications survived conversion. Keeping those differences visible avoids silently moving an international boundary.

## What went to the first app trial

A preliminary cold load of Canada took 0.88 seconds from gzipped GeoJSON and 0.22 seconds from Tiny Well-Known Binary (TWKB). The Ruby writer preserves seven decimal places in two dimensions. A native comparison found zero coordinate differences across 5,428,129 vertices and 42 holes in all 67 North American files. The EU kept plain GeoJSON.

| November 24 candidate | Geometry bytes |
| --- | ---: |
| All 68 files | 27,165,054 |
| Files for the 67 loggable entries | 27,024,032 |
| Original four defaults | 13,257,318 |
| Canada alone | 13,237,024 |
| Nunavut alone | 6,301,383 |
| Internal US outline | 141,022 |

[`0cb45316f`](https://github.com/kyleve/Stuff/commit/0cb45316faf40d66bc658aae1661d7f270fe7a58) delivered the updater on [PR #563](https://github.com/kyleve/Stuff/pull/563). Offline replay matched the normalized source, lock, report and generated files used by [plan 03](03-ship-regions.md). The [first adopted inputs](https://github.com/kyleve/Stuff/tree/c94ce9640dac5f04e19cb8f7293d82c3be96db64/Where/RegionKit/Tools/source/release) preserve that comparison. The [current release](../../Where/RegionKit/Tools/source/release) records both products per subdivision.
