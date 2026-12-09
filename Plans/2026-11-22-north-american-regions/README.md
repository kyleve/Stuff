# How Where counts visits to US and Canadian regions

A traveler who tracks Ontario can earn an Ontario day in Toronto. If they cross into untracked Quebec, Where can still name Quebec in Elsewhere from the saved coordinates. Neither observation adds a second day to a Canada total. Canada groups the provinces and territories in the catalog.

A ferry trip explains why each subdivision has two outlines. North of Port Jefferson, a fix in Long Island Sound can count toward New York. Drawing that same boundary would fill the water around Long Island. Where uses the administrative boundary to count the visit and the shoreline to draw the card. [Plan 06 shows the same stretch of water in both views](06-tracking-and-display-boundaries.md#boundary-products).

## Planning checkpoint

All seven plans are **complete**. The owner selected North America from the November 18 research, requested a review on November 22 and authorized implementation on November 24. [Planning PR #560](https://github.com/kyleve/Stuff/pull/560) and [implementation PR #563](https://github.com/kyleve/Stuff/pull/563) merged on November 25, 2026. The latter brought the work from `codex/north-american-regions` into main at [`6cd90d1ee`](https://github.com/kyleve/Stuff/commit/6cd90d1ee68c008558faeddb1470b24373a6a682). [STU-348](https://linear.app/kve/issue/STU-348) owns issue tracking.

The December 2 documentation review checked the merged result against `e7f6b738b`. The generated resources still match the merge. The numbered records distinguish trials on the implementation branch from the result on main. Their simulator results and timings belong to those revisions. No implementation step remains in this series.

Two later changes matter when reading the records.

- [PR #569](https://github.com/kyleve/Stuff/pull/569) replaced the flat primary picker and its map with [country groups and search](../../Where/WhereUI/Sources/Regions/RegionPickerModel.swift). Expanding Canada reveals choices such as Ontario. Canada itself remains ineligible. The developer map still compares boundaries.
- The Canadian IDs entered shared accounts at version 2 and portable backups at format 8. Later work advanced [account data](../../Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) to 5 and [backups](../../Where/WhereCore/Sources/Backup/BackupArchive.swift) to 11 at the reviewed revision.

For a new data release, follow [RegionKit’s regeneration guide](../../Where/RegionKit/README.md#regenerating) and the [final accuracy checks](07-tracking-accuracy.md#execution-evidence). Before distributing to synced installations, verify the [CloudKit rollout](../../Where/Where/README.md#cloudkit-rollout-and-device-validation), including the optional `WhereStoreCompatibility.changeReason` field in Production. The implementation checks did not establish production deployment or physical-device Spotlight behavior.

## Execution order and planning horizon

The first three plans answered whether Where could add provinces while keeping Canada selectable. Review then changed both country handling and the meaning of an outline. Only the final combination reached main in #563.

| Step | What changed on the branch | What survived the merge |
| --- | --- | --- |
| [01. Link subdivisions to countries](01-region-hierarchy.md) | Fixtures separated catalog membership from tracking eligibility. | Parent lookup needs no polygon reads. A fix has one winner. |
| [02. Rebuild the boundaries](02-boundary-updater.md) | Maintainers could compare and replay a candidate before installation. | The same command manages the newer four publisher products. |
| [03. Try the catalog in the app](03-ship-regions.md) | A 68-file candidate included two national outlines and selectable Canada. | Subdivision IDs, polygon holes, credits and compatibility checks survived. |
| [04. Remove duplicate outlines](04-country-geometry.md) | Canada temporarily used its children for coverage. | Neither country owns a file. |
| [05. Retire country tracking](05-country-parents.md) | Only individual provinces and territories could earn Canadian visits. | Both countries serve as parents. The EU remains a separate bloc. |
| [06. Separate tracking and drawing](06-tracking-and-display-boundaries.md) | Each subdivision gained a shoreline. US tracking gained a displacement limit. | GPS and artwork can disagree over water by design. |
| [07. Verify every tracking source](07-tracking-accuracy.md) | The updater applied the same limit to Canada and required proof for future sources. | The format-4 release certifies 65 tracking files against publisher coordinates. |

## User stories

| ID | What someone can do |
| --- | --- |
| S-01 | Track Ontario and Quebec separately. Identify a visit outside the tracked set in Elsewhere when saved coordinates allow it. |
| S-02 | Find the parent of California or Nunavut, or list either country’s subdivisions without opening a map. |
| S-03 | Rebuild the offline catalog, inspect changes from a publisher and recover an interrupted update. |
| S-04 | Count a ferry crossing where the publisher assigns water to a tracked region and still recognize the coast in the artwork. |

## Requirements

These are the decisions at the merge. Earlier experiments explain how they changed.

| ID | Outcome | Stories | Evidence |
| --- | --- | --- | --- |
| R-01 | Index direct children by parent ID. The US has 52 and Canada has 13. Neither country is trackable. | S-02 | [01](01-region-hierarchy.md), [05](05-country-parents.md) |
| R-02 | Credit one tracked region per fix, use caller order on overlaps and account for that order when judging live confidence. Offer the subdivisions in existing workflows. | S-01, S-02 | [03](03-ship-regions.md), [05](05-country-parents.md) |
| R-03 | Give maintainers one command for dated refresh, offline replay, installation, recovery and drift checks. | S-03 | [02](02-boundary-updater.md) |
| R-04 | Map official features to stable IDs and WGS84 coordinates. Record licences, inputs, fidelity, size and lookup costs. | S-01, S-03 | [02](02-boundary-updater.md), [03](03-ship-regions.md), [04](04-country-geometry.md) |
| R-05 | Keep 66 regions with geometry, plus the separate Other fallback. Credit every use. | S-01, S-02, S-03 | [05](05-country-parents.md), [06](06-tracking-and-display-boundaries.md) |
| R-06 | Use administrative polygons for attribution, distance and confidence. Draw the shorelines and use the drawn shapes for taps in the map picker that shipped in #563. | S-01, S-04 | [06](06-tracking-and-display-boundaries.md) |
| R-07 | Join and credit products by region and purpose. Reproduce both sets offline and check detail at actual drawing sizes. | S-03, S-04 | [06](06-tracking-and-display-boundaries.md) |
| R-08 | Keep each encoded tracking boundary within 25 m of the original publisher boundary in both directions. Preserve shared edges and verify every generated file, including future sources. | S-01, S-03 | [06](06-tracking-and-display-boundaries.md#us-tracking-accuracy), [07](07-tracking-accuracy.md) |

## Scope boundaries

| ID | Limit on this series |
| --- | --- |
| X-01 | Keep the EU outline and Other fallback. The US choices remain the 50 states, DC and Puerto Rico. Census also lists AS, GU, MP and VI. Those four stay outside the catalog. The US Minor Outlying Islands have no record in this source. |
| X-02 | Reuse the existing lists, search, map and manual entry. Country browsing, breadcrumbs and parent labels were outside #563. The later picker change had separate scope. |
| X-03 | Add no automatic country totals. Leave raw observations intact. Reading coordinates against today’s tracked set can change a result. Never guess a province for an old manual entry or correction. |
| X-04 | Maintainers download sources explicitly. The app works offline without a lookup service, runtime boundary downloads or scheduled refreshes. |
| X-05 | Show generalized shorelines. Inland lakes vary by product. Where makes no survey claim and assigns no additional waters. |

## Findings at the start of planning

At `acdae322d`, 54 files occupied 2,156,498 bytes. The default tracker opened four. The decoder discarded interior rings, which could credit a point inside an excluded area. The primary and forecast choices assumed US IDs, and saving Settings could drop Canada. Older readers could discard an unfamiliar region even though its stored representation was still a string. These findings drove the geography and compatibility work in [03](03-ship-regions.md).

The initial research covered the US, Canada and the EU. [Census coverage](https://www2.census.gov/geo/pdfs/maps-data/data/tiger/tgrshp2026/TGRSHP2025_TechDoc_Ch2.pdf) and [Statistics Canada’s product definitions](https://www150.statcan.gc.ca/n1/daily-quotidien/261118/dq261118f-eng.htm) explained the different treatment of water. The first Canadian candidate used land boundaries for everything. The Long Island review showed why the same distinction mattered on both coasts.

## Questions and resolutions

All eight questions are closed. The owner’s later choices below supersede the indicated earlier ones. None blocks further verification.

| ID | Owner decision in November 2026 | Effect |
| --- | --- | --- |
| Q-01 | On the 22nd, let the most specific tracked match win. Ontario originally beat Canada in Toronto. | Plans 01 and 03 tested this. Q-05 removed the competing country match. |
| Q-02 | On the 22nd, keep the US internal and retain its existing tracking choices. | R-01, R-05 and X-01 hold through every outline change. |
| Q-03 | On the 22nd, publish planning for review first. On the 24th, proceed with execution. | #560 records the plan. #563 contains the implementation. |
| Q-04 | On the 24th, [handle both country outlines consistently](https://github.com/kyleve/Stuff/pull/560#discussion_r4685927230). On the 25th, remove the duplicate national data. | Plans 01–03 stored both outlines. Plan 04 derived Canadian coverage while keeping the US internal. |
| Q-05 | On the 25th, use countries only as parents. No migration of country-specific manual days, home, stays or corrections was required. | Plan 05 retired Canada tracking. Saved GPS can still inform Elsewhere. |
| Q-06 | On the 25th, after reviewing the [card](https://github.com/kyleve/Stuff/pull/563#discussion_r4700193764) and [map](https://github.com/kyleve/Stuff/pull/563#discussion_r4700250594), count assigned water and draw land in both countries. | Plan 06 separated the products and kept map taps aligned with the drawn shapes. |
| Q-07 | On the 25th, compare the initial 50 m US cap with 25 m. Choose 25 m and restore detail locally. | Plan 06 replaced the earlier intent to retain US tracking bytes. |
| Q-08 | On the 25th, apply the measured US approach to Canada and future sources. | Plan 07 extended R-08 to every generated tracking file. |

## Plan review and delivery

The [original implementation records](https://github.com/kyleve/Stuff/tree/e7f6b738b03000bbdce0b38473bdf13a990708da/Plans/2026-11-22-north-american-regions) include the publisher research, trial commands and intermediate checks for each version of the boundaries.

The November 22 review at `acdae322d` called out confidence on both sides of a border, interruption during installation and old account and backup readers. The November 24 fixtures and first app candidate answered those concerns. Reviews on November 25 revisited country storage at `c94ce9640` and eligibility at `ab28552e5`.

The paired design review at `6425c8ec6` caught repeated requests that could collide on outline IDs. It also clarified how to credit both uses of the undated EU file. The accuracy comparisons at `5a6d137e8`, `f69ad364d` and `03b6c5bca` led to the US release. Review at `7a63c76a2` required comparison against original Canadian data because the prototype already included a seam repair.

The [merged verification record](07-tracking-accuracy.md#execution-evidence) covers the final bundle. The [catalog](../../Where/RegionKit/Sources/Resources/regions.json), [source lock](../../Where/RegionKit/Tools/source/release/sources.lock.json), [accuracy report](../../Where/RegionKit/Tools/source/release/report.json) and [geographic tests](../../Where/RegionKit/Tests/NorthAmericanRegionTests.swift) let a reader check the result independently.
