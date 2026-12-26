# 04. Merge backups into existing shared history

**Status** `outline` · [US-04 · R-10](README.md#stories-and-requirements) · [STU-349 · Unfamiliar regions](https://linear.app/kve/issue/STU-349) · [STU-358 · Manual-day collisions](https://linear.app/kve/issue/STU-358)

## Summary

Merging an older backup could undo a recent correction or remove a region this app cannot display.

1. **Import compatible history once.** Repeating Merge should leave user records unchanged.
2. **Preserve unfamiliar regions and newer decisions.** Flag days where the phone’s version wins.
3. **Reserve Replace for deliberately starting a new history.**

## An older backup and a newer correction

Imagine merging last month’s backup into your phone. The archive says you spent Friday in Ontario. You have since corrected Friday to New York and removed Ontario from your primary list. You want the missing history in the archive, but you also want those later decisions to survive.

With **Merge**, Where should import compatible changes and flag any day where it had to keep the phone’s version. Importing the same file again should leave user records alone. **Replace** deliberately starts a new generation of history from the archive. The [first rollout](../2026-11-29-where-sync-rollout/01-two-phone-trial.md) uses only Replace on a fresh local installation, so Merge can wait.

## Why a region can disappear during Merge

Export already reads saved regions through `persistedPrimaryRegions()`. Merge also skips its region write when the archive contains no regions. The dangerous case is a **nonempty** archive. Merge builds a list using `primaryRegions()`, which can omit IDs this version of Where cannot display. The setter then deletes rows missing from that list. Even merging an unrelated region can lose one of those unfamiliar IDs. [Backup coordinator](../../Where/WhereCore/Sources/Backup/BackupCoordinator.swift) · [Store reads and writes](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Current backup format](../../Where/WhereCore/BACKUP_FORMAT.md)

Merge each archived region by ID against the raw destination rows. The same targeted write may serve the [region editor in phase 01a](01a-explicit-region-edits.md).

- Preserve omitted and unfamiliar rows, untouched fields and the existing order. Append genuinely new active choices in archive order and keep their archived authors. An empty archive list still writes zero region records.
- If the archive supplies an appearance for an overlapping known region, use that appearance and its saved author, as Merge does today. If it omits the appearance, preserve the phone’s styling.
- Use the membership history from phase 02. A known later removal wins over an old active copy. If every region is inactive, the primary list stays empty until a genuine addition or demonstrably later reactivation arrives.

There is one intentional exception for defaults. When someone has **never configured** regions and merges a nonempty list, Where also saves the extra display defaults under the importing phone’s authorship. Inspect raw membership before applying this rule. An empty list after deliberate deselections can look identical in the UI.

## How to decide what happened on Friday

Today Merge sends each archived day to the ordinary day setter. Two compatible entries on the same date can replace one another. An archived audit can also overwrite the phone’s newer note. [Day resolution](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Strict backup format](../../Where/WhereCore/BACKUP_FORMAT.md)

Use the evidence preserved by phase 03 to distinguish the following cases.

**A missing day.** Check first for a deletion that covers this archived contribution. If the day is genuinely new, insert it with the saved audit and author. Apply the same check to a region removed from an otherwise surviving day.

**Compatible additions.** Suppose Friday contains Ontario and New York on the phone, while the archive adds Québec. Keep all three where the evidence supports addition. Preserve the phone’s existing note, capture details and attribution. Carry the source of each imported contribution as far as the format records it.

**Conflicting versions.** If the archive explicitly assigns Friday to Ontario and the phone explicitly assigns it to New York, keep New York and its author. Finish the import and tell the person in the summary that Where kept the phone’s version of Friday. Continue importing compatible days such as Saturday.

Use that same conflict rule when an older archive lacks enough history to tell a new addition from one the person already removed. The date of the archive and the identity of the importing phone cannot establish when the original edits happened. The owner chose this policy for Merge in Q-09, independently of the UTC rule for ordinary offline editing.

## Why the import summary needs to survive a crash

Before writing, the coordinator prepares a local recovery marker from the archive counts. At that point it cannot yet know which days conflict. It learns that only when it reads the current destination inside the transaction.

Suppose the transaction commits and the app quits before updating the marker. The person still needs the original list of conflicts. Running Merge again against newer history could produce a different list. One option is to save the affected days with the existing receipt at commit and use them to rebuild the summary during recovery. [Recovery and receipt](../../Where/WhereCore/Sources/Backup/BackupImportRecovery.swift)

Keep the existing coordinator loop, ingestion barrier, strict validation and single transaction guarded by generation. Re-read each touched identity inside it. Count every processed record in progress, including days left unchanged. Progress can reach 100% before commit, so wait for commit before reporting success. A repeat import may need its own receipt even if every user record already matches. [Import coordinator](../../Where/WhereCore/Sources/Backup/BackupCoordinator.swift) · [Backup contracts](../../Where/WhereCore/Sources/Backup/AGENTS.md)

## How to verify the change

### Regions and defaults

Give B an unfamiliar raw ID, two custom styles with gaps in their sort order and a retained deselection. First merge an archive with no regions and verify zero region mutations. Then merge one with an overlapping style, the old active Ontario and a new region. Verify that only the new region appears at the end. Check raw values, known authors, order and recognition after reopening.

Repeat with a never-configured destination and one with every region inactive. Only the first should gain the extra defaults on nonempty Merge. Check the importing author on those defaults and archived authors on overlaps.

### Manual days and recovery

- Run the Québec addition twice. Compare IDs, values, the newer note and all available authors after each import.
- Run the conflicting Friday overrides with a compatible Saturday. Swap the two overrides and try again. In both directions verify Friday retains the phone’s choice and authorship, Saturday gains the addition and the summary identifies Friday.
- Export Friday and then remove Ontario on B. Merge twice. Repeat after deleting the whole manual entry. Known older contributions stay deleted. Also use an archive that cannot establish the order and verify the conflict summary.
- Keep an unrelated sample, device and evidence attachment as controls. Interrupt B immediately after commit and resume from its receipt. Verify the original conflict summary, the absence of duplicate contributions and the unchanged payloads and authors.

### Concurrent delivery and Replace

While B imports an archive, deliver a change from A to the same record before the transaction writes. Then deliver an unrelated update. Separately change generations while import is suspended. Compare records and receipts after recovery and delivery. Run Replace on the same data to check generation rotation and restoration of exactly the archived history, including removals.

Keep the existing overlap and missing-appearance cases, exercise archive round trips and replay order-sensitive failures. Inspect user-record mutations separately from recovery bookkeeping. [BackupCoordinatorTests](../../Where/WhereCore/Tests/BackupCoordinatorTests.swift) · [BackupServiceTests](../../Where/WhereCore/Tests/BackupServiceTests.swift) · [fuzzer](https://github.com/kyleve/Stuff/pull/626)

## When to refine

Start the unfamiliar-ID regression independently with a nonempty archive. For full acceptance, use the removal history from phase 02 and the day edits from phase 03 together in a real coordinator import. Resolve how to detect incomplete evidence in older archives under Q-09. [Phase 02](02-retain-deselected-regions.md) · [Phase 03](03-manual-day-edits.md) · [Decision register](README.md#decisions-and-review)
