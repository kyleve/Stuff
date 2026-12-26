# 03. Try the new regions in the app and protect older readers

- Status: complete
- Depends on [01. Country relationships](01-region-hierarchy.md) and [02. Reproducible boundaries](02-boundary-updater.md).
- Covers [S-01 through S-03 and R-01 through R-05](README.md#requirements) within the [original scope](README.md#scope-boundaries).

## Summary

An older app could silently drop a day recorded with a newly introduced Canadian region ID.

1. **Use all 13 Canadian provinces and territories across Where.** The trial’s separate Canada choice was retired before merge.
2. **Protect history from incompatible readers.** The trial checked shared account versions and rejection of newer archives.

## Why the first trial included Canada

Saving a manual day in Nunavut had to work even if a traveler already used Where on another device. That device might understand the shape of a region ID while silently dropping an unfamiliar value. The first app trial therefore tested both the geography and the readers that would encounter new IDs.

The trial ran on November 24. It allowed Canada alongside Ontario. [Plan 04](04-country-geometry.md) removed both national files and [plan 05](05-country-parents.md) retired Canada as a choice before [PR #563](https://github.com/kyleve/Stuff/pull/563) merged. The version checks remained necessary for all 13 new subdivision IDs.

## What changed for existing travelers

The trial linked 52 US jurisdictions to the US parent without changing their identifiers or relative order. Canadian choices appeared in setup, Settings, home and planned stays. Manual days, corrections and Shortcuts could resolve the new names. The primary list retained its five-pick limit, selection order and appearance edits. A traveler could use the list to select Canada even where the map favored Ontario. [The current primary picker](../../Where/WhereUI/Sources/Regions/RegionPickerModel.swift) groups eligible subdivisions by country after [PR #569](https://github.com/kyleve/Stuff/pull/569).

Reading a raw Toronto observation again after selecting Ontario can change its attribution. [LocationHistoryReader](../../Where/WhereCore/Sources/Devices/LocationHistoryReader.swift) still applies explicit replacements. Reclassifying GPS supplies no evidence for rewriting a manual day in a particular province. [Q-05](README.md#questions-and-resolutions) records the later decision about country-specific records.

## Why accounts and portable backups needed separate versions

A backup can move to a different account. An account check alone cannot stop a previous importer accepting an archive and then omitting Ontario on a later read.

- **Shared account.** Version 2 introduced the Canadian IDs. An eligible recording device could advance the shared version. A newer viewer waited for an older recorder. Once a reader enforcing version 1 learned of the advance, it required an update. Offline access depended on the last verified receipt. A scripted transport exercised these transitions. Builds predating the gate cannot enforce it. The [compatibility tests](../../Where/WhereCore/Tests/DataCompatibilityCoordinatorTests.swift) cover admission and lockout.
- **Portable archive.** A real format-7 reader rejected a manual-only format-8 Ontario archive on merge and replace, leaving an existing New York entry intact. The format-8 reader restored Ontario in both modes. The [external upgrader](../../Where/Tools/upgrade-backup.rb) changed only the version in a format-7 California and Canada fixture. The trial reader restored both days. That test predates retirement of Canada.
- **Current readers.** At `e7f6b738b`, the [account version](../../Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) is 5 and the [archive format](../../Where/WhereCore/Sources/Backup/BackupArchive.swift) is 11. The historical numbers identify the first protected versions. [BackupService](../../Where/WhereCore/Sources/Backup/BackupService.swift) checks the current archive format before import.

Withdrawing a boundary release would still leave saved subdivision IDs in circulation. Preserve compatibility checks and readable IDs across any rollback. The [CloudKit rollout guide](../../Where/Where/README.md#cloudkit-rollout-and-device-validation) covers deploying the optional change explanation and updating readers before the recorder. Simulator tests cannot confirm Production configuration.

## What the first real polygons revealed

There were 68 geometry files for 67 loggable entries plus the internal US parent. Source credits covered 53 Census files, 14 Statistics Canada files and the original EU drawing. The US outline contained Guam, but a fix there still resolved to Other. Metadata and ordinary tracking had no reason to open that country file.

Islands and holes mattered independently of file count. The Canadian subdivisions contained 175,385 polygon components. Combining them into one country left 175,300. The US outline had 98. The converter repaired two source polygons and preserved the resulting subdivision parts and holes. [GeoPolygon](../../Where/RegionKit/Sources/GeoPolygon.swift) excludes points inside holes and includes their edges in distance calculations. [Geographic regressions](../../Where/RegionKit/Tests/NorthAmericanRegionTests.swift) cover every Canadian capital, the Ontario–Quebec border and both sides of the Aleutian antimeridian.

An independent GEOS comparison covered 334 points including mainland holes, island edges and Alaska. Every membership result agreed. With the same local distance metric, numerical differences were below a nanometre. This measures agreement between calculations. It says nothing about survey precision.

## Measured release

The [November 24 lock and report](https://github.com/kyleve/Stuff/tree/c94ce9640dac5f04e19cb8f7293d82c3be96db64/Where/RegionKit/Tools/source/release) reproduced byte for byte from a live refresh and an independent offline replay. The lock SHA-256 was `55b4be674a51168ce3f617c254937ccc4104310d2e7057b26f4a9ac888bf2e25`.

| Debug measurement on iPhone 17 with iOS 27.2 | Original catalog | November 24 trial |
| --- | ---: | ---: |
| Installed geometry | 2,156,498 bytes | 27,165,054 bytes |
| Build the default four-region tracker cold | 2.9 ms | 519 ms |
| Build the full tracker after the defaults | 56.5 ms | 617 ms |
| Load source outlines after full tracking | 50.5 ms | 51.5 ms |
| Request the US country outline | Unavailable | 4.3 ms |
| Look up Toronto in the full tracker | 0.13 ms | 0.88 ms |

Canada alone accounted for 13,237,024 bytes and 2,651,899 vertices in the new default load. Both tracker constructions stayed within the one-second instrumentation budget in this run. A separate cold debug host decode of the country data took about 0.57 seconds. These single measurements motivated removing duplicate geometry. Physical-device performance was unmeasured.

## App verification

On iPhone 17 Pro with iOS 27.2, all 1,754 executed RegionKit, WhereCore, WhereUI and WhereIntents tests passed. One optional recorded-GPS export fixture skipped. Hosted tests saved and reopened Canada and Ontario, selected Ontario by map coordinate, logged Nunavut, resolved Vancouver to British Columbia and searched in Shortcuts. Updater, backup, licence, architecture, localization and lint checks passed. The standalone viewer built with the generic Catalyst SDK. The local Mac supported iOS 27.0 Catalyst apps, below the 27.1 target.

Large text clipped the Canadian credit and British Columbia card. Wrapping fixed both in the reviewed captures. The broad run produced 491 captures. Four further AX5 references needed review. With recording disabled, both affected suites passed all 65 repeat captures. Together the assertions covered all 438 references across 27 suites on phone, tablet and accessibility configurations.

[`a6e0bea86`](https://github.com/kyleve/Stuff/commit/a6e0bea861ff0ab6e14d8528f0fb2fa19f1fbaa4) integrated the app and data. [`c94ce9640`](https://github.com/kyleve/Stuff/commit/c94ce9640dac5f04e19cb8f7293d82c3be96db64) recorded final visual review. [Plan 04](04-country-geometry.md) used that exact candidate as its baseline. No production account or device deployment was part of this trial.
