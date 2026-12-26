# 01. Find a subdivision’s country and credit each fix once

- Status: complete
- Depends on no earlier plan.
- Covers [S-01, S-02, R-01 and R-02](README.md#requirements) under [Q-01 and Q-02](README.md#questions-and-resolutions).

## Summary

Adding provinces raised the possibility of counting one GPS fix for both a subdivision and its country.

1. **Find a region’s parent and children without loading geometry.** A country can organize choices without being selectable.
2. **Credit a fix once.** Ontario took precedence over Canada in the trial, and phase 05 later retired country tracking.

## The original Canada and Ontario case

In Toronto, a traveler could once choose Canada. Adding Ontario raised two questions. How should a caller find Ontario’s parent? If both places are tracked, which one earns the day? The first question still matters. [Plan 05](05-country-parents.md) eventually removed the need to choose between a country and its child.

## Why a catalog entry can exist without being a tracking choice

California needs a United States parent even though the user cannot log a US day. Inferring the country from the prefix of `us-CA` would spread the naming convention through callers. Loading an outline to infer the parent would make a simple list depend on expensive polygon reads.

[RegionCatalog](../../Where/RegionKit/Sources/RegionCatalog.swift) indexes explicit parent IDs and returns direct children in manifest order. A node carries a kind, so DC can be a federal district and Puerto Rico a territory. A node can have no loggable region. The loader rejects duplicate IDs, missing parents and cycles. Asking for a parent or its children reads metadata alone. [Catalog tests](../../Where/RegionKit/Tests/RegionCatalogTests.swift) exercise these relationships.

[Region](../../Where/RegionKit/Sources/Region.swift) still encodes as a bare string. Decoding can preserve an unfamiliar ID, while interactive construction validates it against available choices and Other. Catalog order matters because Where also uses it to break day-count ties. Other stays last and has no node or geometry.

## What the first fixtures established

On November 24, [`522a032df`](https://github.com/kyleve/Stuff/commit/522a032dfa77cc0f927a0abf2e29b825a9d1a593) introduced the hierarchy without activating new choices. The fixture US parent had its own file, readable on explicit request. Ordinary state tracking left it unopened. The production catalog still contained the original 54 places. [Plan 03](03-ship-regions.md) later installed the US parent and its children together.

The original Toronto tests gave Ontario the fix when both Ontario and Canada were tracked in either order. Canada won when tracked alone. A fix just outside Ontario could still be uncertain if the phone’s accuracy circle reached Ontario. With Canada alone, that provincial edge could never change the result. A planned stay could ask whether a point was inside Canada independently of which region earned credit.

[Plan 04](04-country-geometry.md) removed the country files. Plan 05 removed country matching. The old tests explain those intermediate choices. They are unsuitable as expectations for the merged catalog.

## Which boundary matters today

[RegionAttributor](../../Where/RegionKit/Sources/RegionAttributor.swift) returns the first tracked polygon containing the point, or Other. The two publishers overlap in a strip along Alaska and Yukon. A point in Alaska can be nearer to entering Yukon than to leaving Alaska. If Yukon has priority, entering it changes the winner immediately. The [overlap test](../../Where/RegionKit/Tests/NorthAmericanRegionTests.swift) reverses the order and checks both the result and the relevant distance.

[WhereCore](../../Where/WhereCore/Sources/RegionAttribution.swift) reads the match and distance from one snapshot. The [live resolver](../../Where/WhereCore/Sources/Location/CurrentRegionResolver.swift) can then judge confidence against the same tracked set. The [history reader](../../Where/WhereCore/Sources/Devices/LocationHistoryReader.swift) respects explicit corrections. Separate observations and manual entries can still support several places on one day. Looking up a name in [Elsewhere](../../Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift) adds no primary credit.

## Verification and handoff

The November 24 generator reproduced all 54 geometry files in six tests with 36 assertions. On iPhone 17 with iOS 27.2, 146 RegionKit, WhereCore and WhereIntents tests passed, followed by 59 focused catalog, geometry, GPS and correction tests. Independent review added coverage for an ineligible stored US ID and priority on unrelated overlaps. [Plan 03’s timing table](03-ship-regions.md#measured-release) preserves the original simulator baseline.

This groundwork merged through [PR #563](https://github.com/kyleve/Stuff/pull/563). [Plan 02](02-boundary-updater.md) used the fixture contract to qualify the first real release. No fixture rollout remains.
