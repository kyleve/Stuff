# Overture boundary trial, December 4, 2026

Use the published tracking vertices intact. The four-country sample reproduced the source exactly and replayed byte for byte. Simplifying each country independently introduced new overlaps on the Swiss border. The existing North American converter correctly rejects the joint sample because France and Italy already overlap in the input.

## What the release contains

I queried [Overture 2026-11-18.0, schema 2.0.0](https://docs.overturemaps.org/blog/2026/11/18/release-notes/) using the [division area schema](https://docs.overturemaps.org/schema/reference/divisions/division_area/). The [inventory](november.json) records country and area IDs, source files, row groups, WKB hashes, bounds, components, holes, vertices and OpenStreetMap revisions. Each country joined to one parent division with no perspective override. All 21 selected area rows were individually valid. Austria, Luxembourg and Switzerland use the same geometry for both purposes. Each other country supplies two shapes.

The named WGS84 probes are hand-selected travel examples based on known city, island, enclave and offshore locations. They test classification and do not establish survey accuracy. Each array contains longitude, latitude and expected country, with an optional different display result. Empty means outside the selected set. Ceuta and Melilla retain the initial exclusion expectation to make the discrepancy reproducible.

- Both roles found the 12 country interiors, Belfast, Corsica, Sicily, the Balearics, Canaries, Madeira and Azores. The point off Nice counted for France only in territorial data. Vatican City and San Marino have separate features and holes in Italy. Monaco, Andorra, Jersey, Gibraltar, Cayenne and Bonaire were outside the selected shapes at the probes.
- Both Spanish roles include Ceuta and Melilla. The territorial mainland component reaches Ceuta across the strait. Dropping disconnected pieces alone cannot implement the initial exclusion. A continental crop would also lose wanted islands.
- These are inventory and sample checks. Recheck every component, uncovered sliver, offshore exception and changed hash before adoption. The source attribution is community mapping. A zero conversion error does not imply an exact legal boundary.

## Where a coordinate has two owners

I intersected each of the 66 pairs per role in EPSG:3035. Areas below are approximate square kilometres. Coordinates are interior witnesses in longitude, latitude order. These measurements describe the source and imply no decision about sovereignty.

| Pair | Territorial | Land | Territorial witness |
| --- | ---: | ---: | --- |
| France and Italy | 0.877 | 0.877 | 6.867341, 45.830125 |
| Germany and Luxembourg | 6.988 | 6.988 | 6.436277, 49.647322 |
| Germany and Netherlands | 275.002 | 0.101 | 6.452503, 53.629480 |
| Spain and France | 115.408 | effectively zero | 3.393552, 42.472626 |

At the French–Italian witness the nearest respective edges are about 278 m and 333 m away. Cutting either shape back to remove the overlap would exceed the 25 m allowance. The German–Dutch land overlap has a separate witness at 6.655524, 53.531396. Native-coordinate edge validation also flags display seams on Belgium–France, Belgium–Netherlands, Spain–France and Spain–Portugal with negligible or zero overlap area. Inspect those seams independently of the territorial product. Pair intersections alone cannot prove there are no gaps.

## Conversion and offline replay

On `eb5a2acdf`, both joint calls to `convert_subdivisions` failed the source coverage check in EPSG:3035 before simplification. Running that function one country at a time gave tracking bounds of 23.995 m (CH and FR), 24.000 m (IT) and 23.973 m (PT). But the decoded France–Switzerland and Italy–Switzerland pairs then failed coverage checks where the originals matched. Reject that shortcut.

Instead I kept all vertices, normalized winding and ring order with `canonical`, encoded with the repository Ruby writer and decoded the TWKB. All 12 original territorial inputs already fit the seven-decimal grid. In the four-country test, every decoded territorial polygon equalled its original and the existing per-country verifier certified **0.000 m** in both directions. Equality preserves every source overlap and shared edge. This bypasses no production guard. An eventual adapter still needs explicit checks across countries. Display used the same encoding with seven-decimal rounding. Counts of parts, holes and vertices survived in both roles. All sample point classifications matched before and after decoding, including the exclusions. The inventory records both hashes for each result.

| Sample | Tracking vertices | Tracking bytes | Display vertices | Display bytes |
| --- | ---: | ---: | ---: | ---: |
| Switzerland | 52,357 | 212,172 | 52,357 | 212,172 |
| France | 79,993 | 337,779 | 75,530 | 314,678 |
| Italy | 76,396 | 310,417 | 75,814 | 307,447 |
| Portugal | 16,882 | 75,906 | 16,279 | 72,416 |

These are compact TWKB bytes before archive compression. Switzerland can share one file. On an Apple M5 Pro, the first local pass took 1.61 s tracking and 0.72 s display. Peak Python process RSS was 153 and 129 MiB respectively. Replay took 1.60 and 0.73 s with 151 and 128 MiB. Measured with monotonic time after imports and macOS `getrusage(RUSAGE_SELF)`, excluding network and child RSS. Both JSON reports and all eight encoded outputs matched under `diff -qr`. These numbers cover only the experiment. App load time and the full bundle remain unmeasured.

## Public distribution assessment

A feasible route is to distribute the adapted European database separately under ODbL alongside every public build. This is an engineering proposal based on the terms consulted December 4. Confirm the actual developer agreements, hosting, credit placement and final package before public release. No data offer has been deployed.

- **Provenance.** The geometry source on every selected area was OpenStreetMap, vintage November 9, 2026. Credit Overture Maps Foundation, the pinned release and [© OpenStreetMap contributors](https://www.openstreetmap.org/copyright). Preserve upstream notices and link the license. Describe filtering, coordinate normalization and encoding. Use independently maintained country labels. Audit any extra attributes against [Overture’s notices](https://docs.overturemaps.org/attribution/), since even a name can have another source such as Esri.
- **Database.** Conservatively treat the extracted, normalized and encoded European layers as derivative databases under [ODbL §§4.2–4.6](https://opendatacommons.org/licenses/odbl/1-0/). Keep them separable from North American data, app code and private history. Include the license, provenance and modification notice with any repository or downloadable copies. Check the collective database analysis if sources are combined. Never include user records in an offer.
- **Store controls.** [Apple’s standard EULA](https://www.apple.com/legal/internet-services/itunes/dev/stdeula/) restricts redistribution of the app. Review the [applicable developer agreements](https://developer.apple.com/support/terms/) and any custom terms. Distinguish the separately licensed database in notices. Plan for restrictions on copying the bundled files. To address both derivative access and §4.7 parallel distribution, host a free, unrestricted, machine-readable copy on the app’s public support site, reachable directly without an account or the app. Offer the exact European TWKB, portable normalized GeoJSON, ID mapping, source release, licenses and hashes together. Key immutable downloads by release and conversion digest. Retain older offers for their recipients, mirror them and check links and file hashes from a signed-out device. Require access at least as practical as obtaining the bundled copy. A private repository or a link to the changing upstream release cannot serve that purpose.
- **Rendered output.** Treat artwork as produced works under §4.3. Provide legible credit and the ODbL reference associated with maps and exports, plus the matching download link. Check compact cards and widgets against [OSM attribution guidance](https://osmfoundation.org/wiki/Licence/Attribution_Guidelines), including a reachable credit surface for constrained layouts. Check detached exports on their own. Settings → About should carry full details. Verify the release build and retain the evidence before distribution. Escalate unresolved notice, independence or access questions for legal review.

See [reproduction instructions](replay.md) for inputs, checks and cache requirements.
