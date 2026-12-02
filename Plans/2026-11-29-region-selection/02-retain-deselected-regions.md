# 02. Keep historical region attribution after deselection

**Status** `outline` · **Follows** [01. Seed and save the regular picker](01-safe-onboarding.md) · **Shared context** [Overview](README.md) · [STU-189 · Medium, originally P1](https://linear.app/kve/issue/STU-189)

## Intended outcome

An owner can explicitly remove Ontario in the regular picker during onboarding or later in Settings. Ontario leaves the active selection on both phones. Yesterday’s visit remains Ontario after reopening Where or restoring a backup. Tomorrow’s visit also counts as Ontario. Until the owner reselects it, Ontario stays outside the primary list and primary suggestions.

| Story | Requirement | Evidence this plan must deliver |
| --- | --- | --- |
| US-02 | R-04 | Verify the same raw GPS sample and effective day before and after deselection. A second fix on a later day counts for Ontario while the region remains inactive. |
| US-02 | R-05 | Either picker sends the same explicit removal. The store retains the region and preserves other changes made since the picker opened. |
| US-02 | R-06 | Both phones resolve duplicated and reordered imports consistently. Merge, Replace and the offline archive upgrade preserve the membership evidence needed to reproduce the history. |

[Plan 01](01-safe-onboarding.md) delivers the shared picker’s edit-only Save and prevents deletion by omission. This phase implements retention when the person deselects a region. Roll out the editable picker on personal history after the history, sync and backup checks below pass. X-01–X-03 apply.

## Current behavior

On main, `setTrackedRegion(false)` still deletes matching rows. `setPrimaryRegions` still removes omitted IDs even though its author-aware wrapper keeps the prior author on an unchanged choice. `persistedPrimaryRegions()` reads saved choices without the display defaults that `primaryRegions()` returns on an untouched store. Both projections omit unfamiliar IDs. Settings already compares its draft to the opening choices and disables region editing on a load failure. A changed draft still submits the complete list. [Store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Author preservation](../../Where/WhereCore/Sources/Persistence/WhereStore.swift) · [Settings draft](../../Where/WhereUI/Sources/Regions/RegionsSettingsDraft.swift)

The report projects raw coordinates through geometry loaded for the current tracked set. The same set also populates active choices and drives live boundary confidence. Deselecting Ontario can therefore change yesterday’s day to Other even though its raw coordinates survive. Existing manual assertions and sample corrections have their own precedence. [LocationHistoryReader](../../Where/WhereCore/Sources/Devices/LocationHistoryReader.swift) · [RegionAttribution](../../Where/WhereCore/Sources/RegionAttribution.swift) · [ReportReader](../../Where/WhereCore/Sources/Reporting/ReportReader.swift)

## Design boundaries

```mermaid
flowchart TD
    S["Regular picker in onboarding or Settings"] -->|Explicit removal| W["WhereServices and store transaction"]
    W --> H["Generation-scoped membership evidence"]
    H --> A["Active picks with order and appearance"]
    H --> G["Geometry for every retained region"]
    H --> B["Lossless backup and restore"]
    A --> P["Primary lists, suggestions and Elsewhere partition"]
    G --> R["Current fixes, historical reports, maps and intent lookups"]
```

Start at `SDTrackedRegion`. Keep the saved row and mark its membership inactive on removal. Filter the primary list by that state and load recognition geometry from every retained known region. A change time and deterministic tie-break on membership may be enough for a delayed duplicate and a later reactivation. Try those cases before considering a separate history of membership edits. Preserve the selection’s known author and the author of the removal. The read that supplies display defaults must distinguish an untouched store from one where every saved membership was deactivated. The latter has an empty primary list. [Store representation](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift)

- Use 01’s edit-only Save in both callers. Apply the same retention rule to the direct untracking API. Reactivation requires an explicit addition. Specify how duplicate physical rows, a delayed earlier addition, or a later reactivation resolve on both phones and in backup Merge. Guard writes with the existing generation and transaction checks. [WhereStore](../../Where/WhereCore/Sources/Persistence/WhereStore.swift) · [Generation and snapshot guards](../../Where/WhereCore/AGENTS.md)
- Active membership feeds primary lists, primary suggestions and the primary/Elsewhere partition. The destination picker can independently suggest Ontario because it was visited or planned. That suggestion never reactivates Ontario. [Destination suggestions](../../Where/WhereUI/Sources/Forecasting/PlanningRegionSelectionModel.swift)
- Every retained region with known geometry remains available to live GPS matching in the app and App Intents, reports, maps and derived day counts. Existing fix-age, accuracy and boundary-confidence checks still govern a current-region result. Keep all reads contributing to a report in one `readSnapshot`, with the existing removal-cutoff, explicit-correction and manual-day rules. Verify both live and historical outputs independently. [ElsewhereResolver](../../Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift) · [CurrentRegionResolver](../../Where/WhereCore/Sources/Location/CurrentRegionResolver.swift)

## Owner decision and compatibility

On November 29 the owner chose to keep recognizing visits after removing a region from the primary list (Q-02). Use the current generation’s retained region set for fixes captured before, during and after deselection. An offline fix can arrive after a later visit and have the same attribution when replayed. Recognition applies to saved memberships available at upgrade and subsequent edits. A prior physical deletion leaves no record from which the upgrader could reconstruct membership.

Round-trip the active and retained region memberships through the archive. Existing membership rows in an older supported archive start active. Preserve their exported identities, order, appearances and recorded authors under the source format. When all saved regions are inactive, Merge and Replace must still carry their recognition history. A missing historical row provides no basis for creating a membership. [04 · Backup Merge](04-backup-merge.md) uses this evidence when an archive and the destination overlap.

Main now runs shared model v5 and backup v11. The v11 export uses persisted choices, carries each region’s `changedByDeviceID`, and has no inactive-membership field. Protect the new semantics through the existing compatibility gate and extend the strict archive and offline upgrader for any new wire fields. For the owner’s one populated phone, keep its original export, upgrade a copy, then load that copy through WhereCore in an isolated store. [Model version](../../Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) · [v11 region contract](../../Where/WhereCore/BACKUP_FORMAT.md#version-11-contents) · [Offline upgrader](../../Where/Tools/upgrade-backup.rb) · [Backup contracts](../../Where/WhereCore/Sources/Backup/AGENTS.md)

## Evidence required for refinement and delivery

| Scenario | Expected observation |
| --- | --- |
| A selects Ontario and New York, customizes Ontario, and records a GPS point inside it. B opens the seeded picker, removes Ontario and saves. A relaunches. | Ontario leaves active choices. Both reports retain the historical day and source sample. A fresh confident Ontario fix on another day resolves there through app and intent lookup and adds that day to the report. Primary suggestions exclude Ontario until reactivation. Repeat through onboarding, Settings and direct untracking, including a delayed earlier fix. |
| A adds a region or changes a style after B opens the picker. B removes Ontario, then reopens the picker. | Ontario stays outside the primary list and remains recognizable. Unrelated fields and previously unseen IDs survive. Saving the reopened picker unchanged produces zero region writes. |
| Compare two physical rows with the same logical region, a late pre-removal row and repeated delivery. | Identical membership evidence produces the same active state on either replica. The removal’s author and the original historical evidence remain attributable. |
| Export after removal. Run Merge twice with the same earlier backup containing active Ontario. Separately Replace into a new generation from the post-removal backup. Repeat with all memberships inactive. | Merge preserves the known later removal and unrelated choices. Replace restores the archived history and exact active set, including empty. Inactive regions still match GPS fixes. Late rows from the prior generation stay outside the restored result. |
| Upgrade a synthetic copy of the owner’s known prior archive shape with the offline tool, then load through WhereCore. Try a shared-version reader older than the new writer. | Surviving picks retain their IDs and facts. The conversion creates no evidence for a region already physically deleted. The compatibility gate blocks the incompatible reader. |

Use [TrackedRegionStoreTests](../../Where/WhereCore/Tests/TrackedRegionStoreTests.swift), [PrimaryRegionStoreTests](../../Where/WhereCore/Tests/PrimaryRegionStoreTests.swift), [ReportReaderTests](../../Where/WhereCore/Tests/ReportReaderTests.swift) and [BackupCoordinatorTests](../../Where/WhereCore/Tests/BackupCoordinatorTests.swift) as starting points. Exercise both picker entry points, widget and intent reads, and the offline upgrade under their owning targets. Synthetic imports cover ordering and replay. Verify signed-device propagation separately.

## Refinement trigger and resume point

December 2, 2026. After 01 delivers the picker’s edit-only Save, run the delayed-add and explicit-reactivation scenarios against the existing row. Refine any ordering or portable history the outcomes require. Final acceptance of an intentional deselection from either picker includes the historical and future GPS checks above.
