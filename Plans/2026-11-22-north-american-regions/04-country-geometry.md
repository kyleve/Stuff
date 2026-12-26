# 04. Remove duplicate country outlines

- Status: complete
- Depends on [01. Catalog](01-region-hierarchy.md), [02. Updater](02-boundary-updater.md) and [03. First app trial](03-ship-regions.md).
- Covers [R-01 through R-05](README.md#requirements) for S-01 through S-03. [Q-04](README.md#questions-and-resolutions) changed storage on November 25.

## Summary

National outlines duplicated subdivision data and Canada’s file alone took more than 13 MB.

1. **Keep both countries in the catalog without storing national geometry.**
2. **Preserve Canada coverage during the trial using its subdivisions.** Phase 05 retired country tracking before merge.

## Why removing Canada’s file needed a trial

The first candidate stored Canada twice, once as a country and again as 13 subdivisions. Its national outline alone cost more than 13 MB. The US file cost less, but ordinary tracking never opened it. The owner asked to remove both copies. At this point a traveler could still track Canada, so simply deleting its file would have lost coverage.

The removal survived the merge. The temporary code for country tracking did not. [Plan 05](05-country-parents.md) explains why it became unnecessary.

## Why a provincial edge could be invisible to tracking

Imagine a fix just inside Ontario whose accuracy circle reaches Quebec. A traveler tracking only Canada would receive Canada anywhere in that circle. Treating every provincial edge as a country boundary would make an otherwise clear fix uncertain. The temporary implementation used all 13 children for Canadian coverage, ignoring shared internal edges while retaining coasts, holes and international borders.

If the traveler also tracked Ontario, the same edge mattered from either side. Ontario won on one side and Canada could win on the other. A province-only request still needed just that province. Drawing Canada reused the child outlines and could show their seams. A US parent lookup remained a metadata operation.

This was the last revision with 67 loggable IDs. Other remained separate. Census still supplied 56 records, but the four unsupported territories lost their only appearance in the geometry when the US file disappeared.

## How much data disappeared

[`6b262b28a`](https://github.com/kyleve/Stuff/commit/6b262b28a6105afeb86da0b0965ce12e7aefa4d7) replaced the [November 24 candidate](03-ship-regions.md#measured-release) with format 2. A live refresh and offline replay matched all 71 candidate files. All 66 surviving geometry files matched the previous bytes. Removing the two country files saved exactly 13,378,046 geometry bytes.

| Measured bytes | With national files | Derived coverage |
| --- | ---: | ---: |
| Bundled geometry | 27,165,054 | 13,787,008 |
| Geometry and manifest | 27,180,802 | 13,801,455 |
| Compressed normalized geometry | 44,321,267 | 22,503,962 |
| Three files for offline regeneration | 44,413,600 | 22,593,242 |

Including the manifest, installed size fell 49.22%. All 184 fixed classifications agreed with the publisher inputs. All 20 generator, command and GIS tests passed. The built simulator app, widget and share extension each contained the same 66 geometry hashes.

The [format-2 release](https://github.com/kyleve/Stuff/tree/6b262b28a6105afeb86da0b0965ce12e7aefa4d7/Where/RegionKit/Tools/source/release) needs its matching reader for reproduction. Format 1 used `geometry.file`, format 2 used `geometryFile` where applicable, and the [merged manifest](../../Where/RegionKit/Sources/Resources/regions.json) describes each purpose separately. Restore the matching generator, reader and data together when comparing historical versions.

## How the team checked the missing seams

An independent optimized Swift host check sampled 1,353 shared edge occurrences. All 8,118 midpoint, endpoint and near-edge membership comparisons agreed with the former country file. At 43 sampled midpoints the largest country-distance difference was 0.0 m.

A second host check found identical membership and distances at 540 sites. Loading the 13 children took 43.1 ms. Boundary queries averaged 5.50 ms and reached 48.74 ms. On a fresh iPhone 17 Pro simulator with iOS 27.2 the default tracker still took 517.4 ms because it needed the whole country. Building the full tracker afterwards took 74.6 ms, loading the source map took 27.2 ms and a Toronto lookup took 0.43 ms. Removing duplicate storage alone did little for the default load.

## What reviewers saw

Selecting Canada colored its land. Selecting Ontario as well gave it a separate color. Provincial seams appeared on the annual card and location backgrounds. The flat picker list remained byte-identical. Review aligned the developer legend with physical files, checked child artwork reuse after a Canada request and tightened manifest validation. About showed 52 Census regions, 13 Statistics Canada regions and the full Canadian notice at AX5.

Four iOS unit bundles passed 1,753 tests on iPhone 17 Pro with iOS 27.2. Two optional archive and GPS fixtures skipped. All 34 formatting tests passed after the caption change. Lint, SwiftFormat, string serialization and architecture checks passed. Review updated 25 image references in six suites. On iPhone 17 with iOS 27.2 the final run passed 33 tests across 27 suites, covering 491 captures and 438 references.

This step was complete before resources were grouped by geography at `ab28552e5` on [PR #563](https://github.com/kyleve/Stuff/pull/563). The lasting rule is visible in [RegionCatalog](../../Where/RegionKit/Sources/RegionCatalog.swift) and its [country tests](../../Where/RegionKit/Tests/NorthAmericanRegionTests.swift). Both country nodes have no geometry.
