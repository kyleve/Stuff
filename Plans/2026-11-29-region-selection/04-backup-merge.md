# 04. Merge backups into existing shared history

**Status** `outline` · [US-04 · R-10](README.md#stories-and-requirements) · [STU-349 · Unfamiliar regions](https://linear.app/kve/issue/STU-349) · [STU-358 · Manual-day collisions](https://linear.app/kve/issue/STU-358)

Phone A’s archive has Ontario and an old manual entry for Friday. Phone B has since removed Ontario from its primary list, added New York to Friday, and corrected Friday’s note. Choosing **Merge** should preserve those later decisions and bring in compatible data from the archive. A repeated import should make no further changes to user records. Choosing **Replace** deliberately starts a new generation from the archive.

## Where Merge loses information today

Merge builds a primary list from the archive and the store’s display projection, then writes it through the full-list setter. The display read filters unfamiliar IDs and may synthesize defaults. The write can therefore delete a saved ID that was never visible to the importer or materialize choices nobody made. The attribution stack skips the write for an empty archived list. A nonempty region archive still passes through the projection and setter. A supplied archived appearance currently wins on overlap. [Backup coordinator](../../Where/WhereCore/Sources/Backup/BackupCoordinator.swift) · [Store reads and writes](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Stack implementation](https://github.com/kyleve/Stuff/blob/f10d81c09c280ce549e64278e2c5e5eabf81796e/Where/WhereCore/Sources/Backup/BackupCoordinator.swift#L533-L546)

Each archived manual day goes through the ordinary day setter. Two additive rows for the same date can replace one another, and the archive’s audit fields can replace a newer note. [Day resolution](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Strict backup format](../../Where/WhereCore/BACKUP_FORMAT.md)

## Proposed Merge behavior

| Data encountered during import | Write rule |
| --- | --- |
| Archived region choices | Inspect stored records by identity in the current generation. Leave omitted, unfamiliar and inactive destination rows intact. An archive with zero regions writes zero region records. Append genuinely new active IDs in archive order after existing picks. Preserve the destination order and all untouched fields. For explicitly supplied appearances on an overlapping known region, preserve the established import rule and carry the corresponding saved author. An absent archived appearance leaves the destination’s styling intact. Preserve the archived author on insertion. Apply phase 02’s ordering of explicit membership changes so an old active row cannot resurrect a later deselection. A destination with all regions inactive has zero active picks until the archive contributes a genuine addition or a provably later reactivation. |
| Archived manual days | Add a previously unseen day with its saved audit and author. Compare the archived contributions with phase 03’s evidence for explicit removals of a day or one of its regions. A removal covering that contribution stays effective. Union compatible additions and keep the destination’s note, capture details and attribution on existing facts. Preserve the source of each imported contribution to the extent the format records it. Conflicts include incompatible authoritative selections and an older archive with too little provenance to distinguish a new addition from a removed one. Keep the phone’s current version on conflict and complete the Merge. Flag the affected day in the import summary and say that the phone’s version was kept. The import time and the importing phone confer no precedence or historical authorship. |
| Other families | Exercise existing sample, evidence and device import behavior as controls. A region or manual-day conflict cannot alter an unrelated row, its author or its attachment. |

Keep these rules inside the existing import transaction with its expected data generation, ingestion barrier, recovery sidecar and commit receipt. Compare each touched identity against the destination at commit. Reuse the archive’s stable identities and original authors; reopening or reimporting the same ZIP must not create a second contribution. A retry of an already committed operation recovers its receipt. An explicit second Merge can have its own receipt and import summary. Preserve strict archive validation, including rejection of unrepresentable input. Continue to use the existing Replace path for a confirmed restore, including its generation rotation and preserved device-removal records and local consent. [Import and recovery](../../Where/WhereCore/Sources/Backup/BackupCoordinator.swift) · [Backup contracts](../../Where/WhereCore/Sources/Backup/AGENTS.md)

```mermaid
flowchart TD
    A["Validate archive"] --> S{"Selected strategy"}
    S -->|Merge| M["Read affected identities in the destination generation"]
    M --> U["Apply compatible additions. Keep the phone’s version on conflict and record the day for the summary."]
    U --> R["Commit changes and receipt together"]
    S -->|Replace| G["Rotate generation and restore the archive"]
    G --> R
```

Proposed import boundary, inside the coordinator’s existing transaction:

```swift
// Store the flagged days with the import result so recovery can show the same summary.
try await mergeRegionMemberships(archive.primaryRegions)
let flaggedDays = try await mergeManualDayHistory(archive.manualDays)
summary.recordManualDayConflicts(flaggedDays)
```

## Evidence for acceptance

- Seed a raw destination ID outside B’s catalog, two regions with custom styles and sparse order, and a retained deselection. Merge an archive with no regions, then one with an overlapping style, the older active Ontario and a genuinely new region. Verify the empty Merge emits zero region mutations, all untouched raw values survive, and only the new region appears at the end of the active list. Repeat with no active destination picks. Validate the effective list and historical recognition after reopening.
- Seed Friday with Ontario, New York and a newer note. Merge an older additive Friday containing Ontario and Québec. Verify the union and the preserved note and provenance. Repeat the Merge and compare record IDs, effective values and author fields.
- Give Friday an explicit Ontario override in the archive and an explicit New York override on the phone. Include a compatible addition on Saturday. Merge finishes with Friday still set to New York and its authorship intact, Saturday updated, and Friday flagged in the summary as keeping the phone’s version. Swap the two overrides and verify the phone’s value still wins.
- Export Friday, then remove Ontario on B. Merging the export twice preserves the later removal and the surviving region. Repeat after deleting the entire manual entry. A known older contribution stays deleted. A fixture whose format cannot establish the order exercises the conflict policy.
- Keep an unrelated sample and evidence attachment on the destination. Verify their payloads and authors after the Merge. Interrupt immediately after commit and resume using the existing receipt. Compare the conflict result as well as the raw records; recovery must not duplicate a contribution.
- Run a two-store integration case where B imports the archive while also receiving A’s saved edits. Inject a same-generation update to a touched identity before the merge write, a later unrelated import and a generation change during a suspended import. Verify the data and receipts after recovery and delivery. Separately use Replace on the same fixture to prove that archive-only restoration, generation rotation and preserved removals still work.

Extend [BackupCoordinatorTests](../../Where/WhereCore/Tests/BackupCoordinatorTests.swift), retaining the existing overlap and absent-appearance cases, and [BackupServiceTests](../../Where/WhereCore/Tests/BackupServiceTests.swift) for archive round trips. Use the [fuzzer](https://github.com/kyleve/Stuff/pull/626) to replay any order-sensitive failure. Verify user-record mutations separately from recovery bookkeeping.

## Refinement trigger and resume point

November 29, 2026. [Phase 02](02-retain-deselected-regions.md) owns retained region history. [Phase 03](03-manual-day-edits.md) owns ordinary day edits. The region and day Merge cases can be investigated independently; refine the corresponding import rule once its representation is known. For full acceptance, exercise both via one real coordinator import. Begin with an unrelated archive deleting a raw region ID and an old Friday record undoing a newer edit. Use Q-09’s confirmed conflict rule when specifying how the importer detects incomplete provenance in older archives. [Decision register](README.md#decisions-and-review)
