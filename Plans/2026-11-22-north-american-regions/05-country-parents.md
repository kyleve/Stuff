# 05. Keep countries in the catalog and track their subdivisions

- Status: complete
- Depends on [04. Remove duplicate country outlines](04-country-geometry.md).
- Delivers [R-01, R-02 and R-05](README.md#requirements) for S-01 and S-02 under [Q-05](README.md#questions-and-resolutions).

## Summary

A traveler needs to know that Montréal is in Canada without earning a second day for the country.

1. **Keep Canada and the US as parents only.** Where never guesses a province for an old Canada selection.
2. **Count an untracked visit as Other.** Elsewhere can still identify the subdivision from a saved coordinate.

## A visit outside the tracked list

A traveler tracks Ontario and visits Montréal. The tracked lookup returns Other. Given the saved coordinate, Elsewhere can still identify Quebec. A caller can then follow Quebec’s parent link to Canada. These are three different questions, and answering the last two never adds a primary day to Canada.

On November 25 the owner confirmed that neither country needed to be a tracking choice. That removed the last reason to combine 13 polygons at runtime or decide when a province should outrank its country.

## What happens to an old Canada selection

[RegionCatalog](../../Where/RegionKit/Sources/RegionCatalog.swift) still recognizes the `canada` and `united-states` nodes. Neither yields a selectable region. There are 65 North American subdivisions with geometry and one EU bloc. Other is the separate fallback. The current picker uses the parent names for browsing under [PR #569](https://github.com/kyleve/Stuff/pull/569).

The [store regression](../../Where/WhereCore/Tests/PrimaryRegionStoreTests.swift) loads Ontario, the retired Canada ID and New York. Ontario and New York keep their order and appearance. Where never substitutes a guessed province. The agreed scope included no migration of country-specific manual entries, home, planned stays or explicit corrections. Raw GPS remains available for attribution against the current tracked set. The [backup and account checks](03-ship-regions.md#why-accounts-and-portable-backups-needed-separate-versions) still protect Canadian subdivision IDs.

Review found one more place a retired choice could survive. Adding the current tracked entities to Spotlight leaves old entries in the index. The [launch indexer](../../Where/WhereIntents/Sources/RegionEntity+Spotlight.swift) now requests deletion of ineligible catalog IDs before indexing tracked entities. Physical-device Spotlight search was outside the checks.

## What changed in lookup cost

Removing Canada from the shared defaults left California, New York and the EU. Production uses the store’s tracked set. [RegionAttributor](../../Where/RegionKit/Sources/RegionAttributor.swift) opens the requested files and uses caller priority where two eligible polygons overlap. [ElsewhereResolver](../../Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift) can load all regions lazily.

The November 25 candidate still held one boundary file per eligible region. Replay and adoption reproduced all 66 files byte for byte. Within the 71-file candidate only Canada’s eligibility and the reported size of the defaults changed. At this stage the three defaults read 20,294 bytes.

| Single debug run on iPhone 17 Pro with iOS 27.2 | Derived Canada in defaults | Subdivisions only in North America |
| --- | ---: | ---: |
| Build default tracker cold | 517.4 ms | 3.6 ms |
| Build full tracker afterwards | 74.6 ms | 540 ms |
| Look up Toronto | 0.43 ms | 0.23 ms |

The full lookup now paid the Canadian loading cost that the default lookup used to pay. [Plan 06](06-tracking-and-display-boundaries.md) reduced that cost again by giving tracking its own files.

## Review and execution

[`5b55c10a8`](https://github.com/kyleve/Stuff/commit/5b55c10a88888db076fd66880ed9b21ede94ed5c) followed the grouped resources at `ab28552e5` and merged through [PR #563](https://github.com/kyleve/Stuff/pull/563). Generator and release tests passed 223 assertions across 15 tests. Five GIS tests and 16 backup-upgrader tests passed. The simulator app, widget and share extension each contained all 66 expected files at this stage.

RegionKit, WhereCore, WhereUI, WhereIntents and app tests recorded 1,800 passes on iPhone 17 Pro with iOS 27.2. Two optional archive fixtures skipped. Tests covered neighboring provinces, overlap priority, Montréal outside the tracked set, reporting, stays and intent eligibility. Review caught a report fixture using Vancouver coordinates for Ontario. SwiftFormat, architecture, string-catalog and guidance checks passed.

In dark mode, Ontario’s coral title and count blended into the Locations card. An adaptive color restored the earlier measured contrast while preserving the light appearance. Tests cover the color and swatch checkmark in both appearances. Review updated 155 images in 19 suites, including accessibility layouts, cards and widgets. All 155 Git LFS pointers matched. With recording disabled, all 72 WhereUI snapshot tests passed across 844 captures on iPhone 17 with iOS 27.2.

Country eligibility was settled here. The next review concerned [which parts of a jurisdiction to draw](06-tracking-and-display-boundaries.md#boundary-products).
