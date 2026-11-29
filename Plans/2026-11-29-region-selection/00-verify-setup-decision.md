# 00. Persist the region decision and upgrade the one source phone

**Status** `ready` · **Dependencies** None · [Overview](README.md)

## Deliverable

Where can answer “has the account chosen primary regions?” independently of how many rows are present. The owner has one installation, A. Upgrade an export from A, then establish its decision before B is installed. The deliverable is the storage contract, offline upgrader and tests. The owner’s personal cutover is a separate operation. US-01 / R-01 and R-03 apply, with the backup portion of R-06. [STU-356](https://linear.app/kve/issue/STU-356)

## Decision and ownership

In WhereCore, add explicit generation-scoped decision state to the regular Where store and its mirrored schema. The persistent fact is a bit with two meanings: still to choose, or chosen. The reader has a third result, **unknown**, when it lacks admissible evidence. This is the one-owner rollout’s bootstrap rule:

| Durable evidence in the current generation | Result |
| --- | --- |
| A confirmed choice, even with zero active rows or the list still arriving | Already chosen. No subsequent onboarding write. |
| Explicit first-setup state from a verified new local source, or newly created reset generation | The initializing installation can choose once. B waits if it sees A’s unchosen state. |
| No evidence on a joining cloud installation, failed read, partial authority, or retired scope | Unknown. Wait and offer Retry. |

Represent the initializing installation using Where’s existing installation IDs where the bootstrap needs it. Keep mutable primary choices in their existing rows. Make the chosen fact monotonic for one generation: a late or duplicate unchosen record cannot reverse it. Read all evidence in the same store snapshot as the generation. The resolver must not depend on row arrival order. Use the marker when projecting and exporting an empty list: an untouched local source may display synthesized defaults, while chosen-empty stays empty. If the marker arrives first, leave missing rows unmaterialized and let normal import refresh the list. The marker lives in the synced store. Device-local consent and onboarding preferences retain their current ownership. [WhereStore](../../Where/WhereCore/Sources/Persistence/WhereStore.swift) · [Generation contract](../../Where/WhereCore/AGENTS.md)

```mermaid
flowchart LR
    A["A: saved selection"] --> U["Upgrade and verify an export copy"]
    U --> S["A: chosen marker and region rows"]
    S -->|Mirror in either order| B["B: read current generation"]
    B -->|Marker present| K["Skip region pages"]
    B -->|Evidence pending| W["Wait and offer Retry"]
```

```swift
// Proposed store reads. A stored chosen marker dominates an earlier unchosen state.
enum RegionSetupDecision {
    case chosen
    case mayInitialize(WhereDataGenerationID)
    case unknown
}
```

## Steps

1. Add the decision read and narrow initialization write under `WhereCore/Sources/Persistence`. Within `perform(expectedDataGenerationID:)`, read a pinned snapshot, verify the original initializing installation and admitted generation, then commit confirmed selections and their marker in one local save. An existing choice short-circuits with zero region writes. Use initialization inserts for a verified empty source. Confirmed explicitly chosen rows on A already constitute a decision to preserve during conversion. On B, rows arriving ahead of the marker do not grant authority to initialize. Capture IDs/appearance/order and the original author. An explicit Settings save also sets chosen, even if the active set later becomes empty. Never set unchosen merely because a cloud receiver found no rows. Initialize a truly new first phone from its known new local-only store. In this Development rollout, it can then move to the CloudKit validation build; a bare cloud installation with missing state waits. A reset that deliberately creates a new generation can establish a fresh initial state for the resetting installation.
2. Extend the strict archive envelope, export, Merge, Replace, offline Ruby transform and backup documentation. Keep the marker in backup data independently of the destination installation’s local setup status. A new-format archive carries the decision separately from the list. Replace applies the archived decision to the destination’s new generation; for an explicitly unchosen restore, bind any first-choice grant to the restoring source as part of that deliberate operation. Restore completes onboarding as it does today. The owner can then choose regions in Settings on A to publish chosen before adding B. Merge keeps a chosen decision on either side and never clears it with an unchosen import. On a chosen-empty destination, merge the archived choices into the persisted set. Do not synthesize default rows. Preserve the existing treatment of defaults only for an explicitly untouched destination, and preserve stored authors for overlapping explicit choices. A chosen-empty archive remains chosen across export and Replace. After stack #574, the reviewed baseline is account model v5 and archive v11. Read the actual versions before assigning the next numbers. An older writer could ignore the marker and replace rows by omission, so use the existing compatibility gate for the incompatible write contract. [Archive contract](../../Where/WhereCore/Sources/Backup/AGENTS.md) · [Stack format](https://github.com/kyleve/Stuff/blob/eac66013d9e8a538cf777ab73db3941dc5c223a8/Where/WhereCore/BACKUP_FORMAT.md)
3. Use the existing upgrade script on **exported archives**. For the owner's export, the selection on A is authoritative. Carry explicit picks, ordering, styles and known authors through conversion. When the old archive cannot represent intent (for example, synthesized defaults or an empty array), take an explicit chosen/unchosen input for that conversion. If A confirms the archived list was solely synthesized defaults, convert it as unchosen with zero *explicit* picks and show the normal fallback. If A actually chose those same regions, preserve them as chosen. Reject an unchosen override that conflicts with confirmed nondefault picks or customized rows. Do not guess or manufacture region rows to express the bit. An invalid new-format archive fails validation. No runtime legacy decoder or general migration for older installs is needed. [Upgrader](../../Where/Tools/upgrade-backup.rb) · [Strict loader](../../Where/WhereCore/Sources/Backup/BackupService.swift)
4. For the eventual personal cutover, export from A *before* installing the incompatible writer, keep the original outside the app, and verify a converted copy in a disposable store through WhereCore. Restore is onboarding-only. Verify the destination build and App Group first. If A already has Where Development in that same App Group, installing over it does not reopen onboarding. Use a fresh isolated Development installation on A if its separate store is verified. Otherwise arrange an owner-approved local reinstall after verified export, with CloudKit disabled during restore. Do not reset or Replace a shared live account to reach onboarding. A fresh installation has its own installation identity and recording consent; imported facts retain their original authors. Confirm data and marker on A. Then opt A into CloudKit and install the matching Development build on B. B waits for the marker in the same account and generation. If delivery stalls, use Retry and inspect A’s account and export progress before attempting recovery. [Backup UI contract](../../Where/WhereUI/Sources/Settings/AGENTS.md)

## Acceptance and verification

Run from the repository root after implementation.

| Scenario | Expected observation and check |
| --- | --- |
| A chose Ontario and New York, A chose a set identical to defaults, A explicitly chose zero, and an untouched first phone | The first three return chosen. Only the verified untouched initializer can start selection. A failed read never becomes first setup. Extend the suite and run `./test --only WhereCoreTests/PrimaryRegionStoreTests`. |
| B starts empty; marker and rows arrive in either order; retry arrives twice; old unchosen arrives last | While the verified marker is absent B can wait without writing. With the chosen marker B skips, including when no rows are visible. No defaults appear as explicit picks when the marker arrives first. The ordered list and authors eventually match A. Exercise via separate in-memory stores and independent external saves, then re-read after reopen. |
| Finish is suspended; an external commit changes the evidence, the scope retires, or Reset creates a new generation | Reject stale authority. Retry from a fresh read. No change to B’s or A’s established choice. A test that substitutes `primaryRegions().isEmpty` for the decision must fail. |
| Archive chosen-empty and unchosen; preserve A’s record identities and styling; Merge both directions, then Replace and re-export | Run `./test --only WhereCoreTests/BackupServiceTests --only WhereCoreTests/BackupCoordinatorTests` and `ruby .agents/skills/upgrade-where-backup/scripts/upgrade_and_verify.rb INPUT.zip OUTPUT.zip` on a synthetic pre-change export using actual paths and the relevant conversion inputs. Inspect the loaded archive and exact per-family counts. Merging an archive containing only Ontario into a chosen-empty destination yields exactly Ontario. A corrupt marker or conflicting choice input fails before modifying the source. |
| Schema and compatibility | Run `./test WhereCoreTests`, `./swiftformat --lint` and the matched architecture checks. Verify the relevant Development schema and signed rollout on disposable data before using a personal archive. |

## Progress and recovery

- [ ] Add and test the store marker, monotonic resolution and initialize-once operation.
- [ ] Round-trip the marker and extend the offline upgrader with the integrated versions.
- [ ] Verify upgrade, restart, stale-generation and two-store delivery cases; review and publish.

November 29, 2026. The owner confirmed one existing installation and an offline upgrade path. This replaces the earlier discovery question about inferring choices across unknown older accounts. If a conversion is ambiguous, keep the original and retry the copy with an explicit decision. If persistence or import fails, preserve existing restore recovery and stop before adding B. **Resume:** on an implementation request, inspect merged stack #574 interfaces and write the chosen-empty versus never-chosen regression first. No app code or personal data changed during planning.
