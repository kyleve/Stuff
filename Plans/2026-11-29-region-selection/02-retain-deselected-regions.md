# 02. Keep historical region attribution after deselection

**Status** `outline` · **Follows** [01a · Edit shared choices](01a-explicit-region-edits.md) · **Shared context** [Overview](README.md) · [STU-189 · Medium, originally P1](https://linear.app/kve/issue/STU-189)

## Summary

Removing a region from the primary list can also erase its contribution to a traveler’s reports.

1. **Keep counting both past and future visits to a deselected region.**
2. **Leave the region off the primary list until someone chooses it again.** A delayed sync must not undo the removal.

## Moving away from Ontario

Suppose Ontario was a primary region while you lived there. After moving, you remove it in Settings. You still expect last year’s report to show the days you spent there. When you go back for a visit next summer, you want that visit to count too. Ontario should stay off your primary list until you choose it again.

The owner confirmed this behavior on November 29 (Q-02). Phase 01 skips the picker when choices exist, so this work can wait until shared region editing is needed. This phase handles the case where someone **deliberately** removes one, through Settings or the direct untracking API. Verify both past and future visits before using that action on personal history. [Join without editing](01-safe-onboarding.md)

## Why an old visit can disappear

Where stores GPS coordinates. It works out which region contains a point by checking those coordinates against the boundaries of the regions it tracks. It uses that same set to populate the primary list and to decide how confidently it can place a live fix near a boundary.

Today `setTrackedRegion(false)` deletes the matching rows. `setPrimaryRegions` also deletes omitted IDs, even though its wrapper keeps the author on an unchanged row. Once Ontario is gone, Where can rebuild yesterday’s report and show Other for exactly the same coordinates. Corrections and explicit manual entries have their own precedence. [LocationHistoryReader](../../Where/WhereCore/Sources/Devices/LocationHistoryReader.swift) · [RegionAttribution](../../Where/WhereCore/Sources/RegionAttribution.swift) · [ReportReader](../../Where/WhereCore/Sources/Reporting/ReportReader.swift)

This also affects Settings. It disables editing on a failed read and skips unchanged saves, but a changed draft still submits the complete list. Both the persisted and display reads omit unfamiliar IDs. The display read can additionally supply defaults on an untouched store. An omitted ID therefore tells us very little about whether the person meant to remove it. [Store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Author preservation](../../Where/WhereCore/Sources/Persistence/WhereStore.swift) · [Settings draft](../../Where/WhereUI/Sources/Regions/RegionsSettingsDraft.swift)

## Give the two uses of a region separate rules

Start by retaining the existing `SDTrackedRegion` row and marking it inactive on removal. Only active rows belong in the primary list. Every retained region with known boundaries can still identify visits. Apply this rule to the current history regardless of when a fix was captured or delivered. A late fix recorded offline should get the same result when replayed. [Store representation](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift)

```mermaid
flowchart TD
    S["Shared region editor in Settings"] -->|Explicit removal| W["WhereServices and store transaction"]
    W --> H["Generation-scoped membership evidence"]
    H --> A["Active picks with order and appearance"]
    H --> G["Geometry for every retained region"]
    H --> B["Lossless backup and restore"]
    A --> P["Primary lists, suggestions and Elsewhere partition"]
    G --> R["Current fixes, historical reports, maps and intent lookups"]
```

### Which choices should people see?

Use active rows for primary suggestions, ordering and the split between primary regions and Elsewhere. After the last deselection the list should be empty. This differs from an untouched store, where Where can suggest defaults. Only an explicit addition brings a region back.

The destination picker can still suggest Ontario based on a visit or a planned trip. Merely showing that suggestion leaves the primary list alone. [Destination suggestions](../../Where/WhereUI/Sources/Forecasting/PlanningRegionSelectionModel.swift)

### Which visits should count?

Use all retained known boundaries in live app and App Intent lookups, historical reports, maps and derived day counts. Continue to check the age and accuracy of a fix and the confidence near a boundary.

Read everything contributing to a report in one `readSnapshot`. Preserve existing rules for removal cutoffs, explicit corrections and manual days. Test live and historical results separately because they follow different read paths. [ElsewhereResolver](../../Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift) · [CurrentRegionResolver](../../Where/WhereCore/Sources/Location/CurrentRegionResolver.swift)

### What happens when changes arrive out of order?

Route removal from the picker through the explicit edit from phase 01a. Apply the same retention rule to direct untracking. Check the active generation inside the transaction so an old draft cannot change replaced history.

Try delivering the original addition after its removal, duplicating physical rows and then explicitly reactivating Ontario. Both phones and Backup Merge should agree on the resulting membership. Keep the known author of the selection and the author of its removal. A membership change time and a stable way to break ties may be enough. Use these cases to find out whether a separate history of edits is necessary. [WhereStore](../../Where/WhereCore/Sources/Persistence/WhereStore.swift) · [Generation and snapshot guards](../../Where/WhereCore/AGENTS.md)

## What a backup must preserve

The current shared model is v6. Backup v12 exports persisted choices and their `changedByDeviceID`, but has no field for inactive membership. Extend the strict format and offline upgrader for any new fields, and use the existing compatibility check to keep older incompatible readers out. Keep phone A’s original export, upgrade a copy and load that copy through WhereCore in an isolated store. [Model version](../../Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) · [Region authorship](../../Where/WhereCore/BACKUP_FORMAT.md#version-11-contents) · [Offline upgrader](../../Where/Tools/upgrade-backup.rb) · [Backup contracts](../../Where/WhereCore/Sources/Backup/AGENTS.md)

Treat surviving choices in older supported archives as active. Preserve their IDs, order, appearances and any authors the source recorded. A row that an older build already deleted leaves too little information to reconstruct a selection.

Export retained rows even when every choice is inactive. Merge needs enough history to recognize a later removal. Replace must restore the exact active set and recognition history into its new generation. [04 · Backup Merge](04-backup-merge.md)

## How to verify the change

These cases cover US-02 and the boundaries X-01 through X-03 in the overview.

**Past and future visits (R-04).** On A, select Ontario and New York, customize Ontario and record a point inside it. Remove Ontario on B and relaunch A. Compare the original sample and effective day before and after. On another day, check a fresh confident fix through the app, widget where applicable and intent, then verify the report counts it. Repeat with an earlier fix delivered late.

**Deliberate removal (R-05).** Exercise Settings and direct untracking. Check that joining from onboarding still skips the editor when choices exist. While B’s picker is open, have A add a region or change a style. After B removes Ontario, check that unrelated fields and unfamiliar IDs survive. Reopen and save unchanged. Verify zero writes. Ontario stays out of primary suggestions until reactivated.

**Sync and restore (R-06).** Repeat and reorder the same changes on both phones. Include duplicate rows for a single logical region. Check that both agree on membership, retain historical evidence and identify who made the removal. Verify actual propagation on signed devices separately from these synthetic imports.

Export after removal, then merge an earlier backup with active Ontario twice. Check that Ontario stays inactive and other choices survive. Replace into a fresh generation from the post-removal export and deliver an old row from the previous generation. Repeat with every region inactive. Check recognition and the exact active list after each restore.

Finally upgrade a synthetic copy matching the owner’s older archive. Check surviving choices through WhereCore, including the absence of any invented history for previously deleted rows. Confirm the compatibility check blocks a reader too old for the new writer.

Exercise picker, widget, intent and upgrader paths in their own targets. Start with the existing store, report and backup suites. [TrackedRegionStoreTests](../../Where/WhereCore/Tests/TrackedRegionStoreTests.swift) · [PrimaryRegionStoreTests](../../Where/WhereCore/Tests/PrimaryRegionStoreTests.swift) · [ReportReaderTests](../../Where/WhereCore/Tests/ReportReaderTests.swift) · [BackupCoordinatorTests](../../Where/WhereCore/Tests/BackupCoordinatorTests.swift)

## Refinement trigger and resume point

Once phase 01a supplies explicit removals, replay the delayed addition and reactivation against the existing row. Use the results to decide how much ordering and authorship information must survive sync and backup.
