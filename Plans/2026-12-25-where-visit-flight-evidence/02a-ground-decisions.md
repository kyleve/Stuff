# 02a — Preserve a ground choice across sync and backup

- Status: ready
- Depends on: [02 — Sync detected flights and hold visits until fixes confirm a stop](02-visit-presence.md)
- Shared context: [Overview](README.md)

## Summary

Today’s data format cannot distinguish a deliberate ground choice from a reset.

1. **[Store “Count as ground” separately from a reset.](#what-survives-an-upgrade)** The choice follows one fix’s GPS location so Elsewhere can still name the place.
2. **[Preserve choices across sync and restore.](#2-keep-the-new-choice-readable)** Use data version 7 and backup format 13, with an external upgrade for older backups.
3. **[Preserve Phase 02 totals.](#1-store-one-decision)** The control arrives in [Phase 03](03-airborne-presence.md#keep-correction-review-and-display-consistent). Release 02, 02a and 03 together.

## Review focus

- [What survives an upgrade?](#what-survives-an-upgrade) Could an older day reset accidentally make every point count as ground?
- [Keep the new choice readable](#2-keep-the-new-choice-readable) Can an older installation mistake a ground choice for a reset?

## What survives an upgrade?

[Day reset](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/SampleAttributionReset.swift) writes a new reset decision for every GPS point on that day, even points the traveler never reviewed. Reusing reset as a ground choice would opt all those points out of automatic exclusion. A fixed region can also age badly. Pinning Other prevents [ElsewhereResolver](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift) from identifying the specific place.

Use one decision per immutable [SampleAttributionRevision](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/SampleAttributionRevision.swift). An illustrative sequence for a single point shows why the latest decision matters.

| Winning revision | Stored decision after upgrade | If 03 identifies the fix as airborne |
| --- | --- | --- |
| Old exclusion, empty replacement | `regions([])` | Excluded |
| Old reset, missing or null replacement | `automatic` | Excluded automatically |
| New Count as ground | `countAsGround` | Count the current GPS place |
| New day reset | `automatic` | Excluded automatically |
| Earlier ground revision arrives late | Still `automatic` | Excluded automatically |

A nonempty legacy replacement maps to `regions(savedSet)`. Keep the complete history so [03's attribution policy](03-airborne-presence.md#which-fixes-lose-their-regions) can apply saved regions when a point loses its airborne classification. No legacy revision implies a ground choice.

## Steps

Use [WhereCore](../../Apple/Apps/Where/WhereCore) paths and follow the [module](../../Apple/Apps/Where/WhereCore/AGENTS.md), [backup](../../Apple/Apps/Where/WhereCore/Sources/Backup/AGENTS.md), [resolution](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/AGENTS.md) and [test](../../Apple/Apps/Where/WhereCore/Tests/AGENTS.md) contracts. Recheck both version numbers against the implementation base. Land the following interdependent changes in one verified groundwork commit so no intermediate build writes a new shape under an old version.

### 1. Store one decision

Replace optional replacement regions in the domain revision with a synthesized Codable decision enum using the cases above. Preserve bare IDs, authors, timestamp precision, timestamp then UUID ordering and `nextUpdatedAt`. Include the decision in equality and portable duplicate validation. A revision may arrive before its sample. Preserve it and apply a ground choice only to a timed fix.

In `Persistence/SwiftDataStore.swift` retain `SDSampleAttributionRevision.replacementRegionIDs`. Add a nullable ground marker. Absence preserves the old column's meanings. A positive marker requires absent replacement IDs. Reject impossible combinations through the corrupt-history path and keep strict export failures. Test opening an existing synthetic store and a new store. No history rewrite or in-app migration code.

Convert `SampleAttributionReset`, `SampleCorrectionCoordinator`, in-memory storage, test helpers, `LocationHistoryReader`, `ElsewhereResolver` and `RegionArrivals` together. Only explicit regions supply a replacement. Ground uses current GPS attribution and remains eligible for Elsewhere lookup. Existing writers continue to issue only existing choices. Keep the [02 projection](02-visit-presence.md#keeping-edits-reversible) intact.

### 2. Keep the new choice readable

Version 6 reads an absent replacement as a reset. It cannot see the ground marker, so it could misinterpret Count as ground. Append version 7 to [DataModelVersion](../../Apple/Apps/Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) with a localized explanation. Review the additive [flight model](02-visit-presence.md#what-syncs) and ground marker together in the CloudKit schema. Keep the existing gate, account-bound receipts and eligible recorder publication. Updating all installations first is a rollout precaution. Where cannot require an offline device to acknowledge the change.

For example, an offline version 6 tablet with a valid receipt can still show earlier totals. Once it verifies the shared version is 7 it must require an update before accessing the data. After updating, the same fixes, choices, clock and tracking settings must give the same place on both installations.

Bump [BackupArchive](../../Apple/Apps/Where/WhereCore/Sources/Backup/BackupArchive.swift) from 12 to 13. Require the synthesized decision field. Pin literal encodings for every case in [BACKUP_FORMAT.md](../../Apple/Apps/Where/WhereCore/BACKUP_FORMAT.md) and tests. Keep app import current-only. In [upgrade-backup.rb](../../Apple/Apps/Where/Tools/upgrade-backup.rb) convert older revisions after normalization and device backfill. Validate legacy inputs before conversion and current decisions and immutable duplicates afterward. Preserve array values and compare region sets independent of order.

Keep the [synced flight results](02-visit-presence.md#what-syncs) and local progress marker outside the ZIP. Only the new decision requires the archive change. On Merge or Replace, derive flights again from the receiving generation's observations after device cutoffs. Retain revision ordering, including choices synced before their fixes. Never import recording consent.

A ground choice refers to one GPS identity. [Import validation](../../Apple/Apps/Where/WhereCore/Sources/Backup/BackupService.swift#L364-L376) checks origin, but [a same-origin write](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1349-L1375) can replace the coordinate. Reject divergent copies of one GPS ID within an archive before either strategy writes. In Merge also check against the receiving history inside the transaction. Compare at archive precision and allow identical retries. A choice must never silently move to a different observation.

Adjust the [independent verifier](../../.agents/skills/upgrade-where-backup/scripts/upgrade_and_verify.rb) to check the semantic mapping and preserve every other portable field, row order and asset. Keep conversion solely in the upgrader. Update the module README and upgrade documentation.

## Acceptance and verification

From the root follow [running-tests](../../.agents/skills/running-tests/SKILL.md) and the [backup verification procedure](../../.agents/skills/upgrade-where-backup/SKILL.md).

- **R-08, R-10.** Run `./test --only WhereCoreTests/SampleAttributionRevisionTests --only WhereCoreTests/SampleAttributionResetTests --only WhereCoreTests/DayJournalTests --only WhereCoreTests/SwiftDataStoreTests --only WhereCoreTests/BackupServiceTests --only WhereCoreTests/BackupCoordinatorTests`. Test current export, merge twice, replace, relaunch, revision before sample, equal-time winners and delayed older edits. Check reset atomicity, conflicting immutable IDs, malformed decisions and direct v12 rejection. Compare 02 totals and proposals on the same legacy inputs. A seeded ground decision in Other must still resolve to a named place in Elsewhere.
- **R-10, R-11.** Repeat the store and archive checks after [02](02-visit-presence.md#acceptance-and-verification) with format 13. Inspect exported contents, import into a fresh store, then count a pending trip's ground exception before and after delayed confirmation. Try same-origin conflicting GPS IDs in both orders. Verify atomic failure with the previous data intact. Repeating an identical import must preserve the result and recorder.
- **R-10.** Run `mise exec -- ruby Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb` and `ruby .agents/skills/upgrade-where-backup/scripts/upgrade_and_verify.rb INPUT OUTPUT` with an independently authored synthetic v12 ZIP and fresh output path. Cover every legacy choice, earlier upgrade chains and rechecking a v13 archive containing ground. Verify counts, decision meanings, asset bytes and the production decoder. Demonstrate rejection of a deliberately altered upgrade.
- **R-10.** Run `./test --only WhereCoreTests/DataModelVersionTests --only WhereCoreTests/DataCompatibilityCoordinatorTests --only WhereCoreTests/DataCompatibilityReceiptTests --only WhereCoreTests/WidgetDataAccessTests`. Verify the reason, older client lockout after observing the floor, recorder versus viewer admission and stale widget denial. Recheck [CompatibilityPublication](../../Specifications/Where/CompatibilityPublication/README.md) with `./tla-check CompatibilityPublication`. Require all [manifest](../../Specifications/Where/CompatibilityPublication/manifest.json) outcomes including the broken and reachability controls. This checks publication ordering only. No new coordination protocol is proposed.
- Follow [agent maintenance](../../.agents/references/agent-maintenance.md) for verifier changes. Run `./sync-agents`, `./sync-agents --check`, `./xcstrings --lint`, `./swiftformat --lint` and `./test`. Record the install and schema checks separately from local verification.

## Recovery

Never release the version bump alone. If conversion or schema verification fails, retain the original archive, stop rollout and resume from a failing fixture. Once a floor has been published, fix forward with a compatible reader. Never lower server or receipt versions or turn an unreadable decision into a reset.

## User stories and requirements

[US-02, US-03 and US-04](README.md#user-stories) map to [R-08, R-10 and R-11](README.md#requirements) through decision persistence, restore and old-data checks. [X-01–X-04](README.md#not-required-and-explicitly-avoided) apply.

## Decisions and revisions

[Q-08 and Q-09](README.md#questions-and-resolutions) authorized distinct decisions and compatible storage on 2026-12-25. [Shared decisions](README.md#shared-decisions) cover the change to X-01.

## Progress

- [ ] Verify old and new storage, compatibility and upgrade paths together.
- [ ] Reassess the decision mapping before 03.

## Execution record

Not started.

## Resume point

Await implementation authorization and verified 02. Check the current version history and create the pre-change fixtures before step 1.

## Outcome

Not started.
