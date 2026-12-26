# 01 — Preserve who recorded a location and who corrected it

- Status: complete
- Depends on: None
- [Series overview](README.md)
- Merged in [#573](https://github.com/kyleve/Stuff/pull/573) as `3a8349062` on December 2, 2026

## Summary

Correcting a point on another device could make the original recording appear to belong to the editor.

1. **Keep the GPS fix with the installation that observed it.**
2. **Identify the device that corrected the region separately.** Both identities survive backup and restore.

## A correction from a second device

A tablet can fix a border crossing on a phone's track while the tablet's own recording is off. If that edit replaces the recorder, the point can move to the wrong flight track or disappear when someone removes the tablet. Where needs to answer two questions independently. Which installation observed the point? Which one changed the regions Where counts for it?

Core and backups expose both answers under [R-03, R-04 and R-06](README.md#requirements) for [US-02 and US-03](README.md#user-stories). The [series boundaries](README.md#scope-boundaries) keep the existing history screens. [Names](02-device-names.md) and [non-GPS assertions](03-action-attribution.md) followed separately.

## What a correction saves

Here is one illustrative history. Each row refers to the same sample UUID.

| Action | Record Where keeps | Device on that record |
| --- | --- | --- |
| Phone records a fix | Raw coordinates, time, accuracy and any motion readings | Phone in `recordingDeviceID` |
| Tablet selects Ontario | Revision with the replacement region set | Tablet in `changedByDeviceID` |
| Tablet excludes the point | Revision with an empty set | Tablet |
| Phone restores automatic attribution | Revision with no replacement value | Phone |

All three revisions can travel independently. [SampleAttributionRevision](../../Where/WhereCore/Sources/DataResolution/SampleAttributionRevision.swift) selects the latest timestamp and breaks ties by revision UUID. An identical replay is harmless. Two versions of the same immutable revision that disagree about the author are an error. A revision can arrive before its sample or either profile.

A reset needs its own row even when the reader sees no active correction. Otherwise an older correction arriving later could undo the reset. [SampleAttributionReset](../../Where/WhereCore/Sources/DataResolution/SampleAttributionReset.swift) reads the prior history together and advances past the known winner, even if its clock was ahead. Clearing a year can erase a raw fix and still leave a reset bearing the clearing installation's ID.

## Where the recorder can be lost

At the November 27 baseline `a6b213ebe`, [LocationIngestor](../../Where/WhereCore/Sources/Location/LocationIngestor.swift) already supplied an ID on live writes. But [LocationSample](../../Where/WhereCore/Sources/Location/LocationSample.swift) also represents a fix waiting to be accepted. The [store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) could save one without an ID or replace a sample under an existing UUID. Fixing only the live caller would leave direct writes, journal batches and imports exposed.

The merged code requires a recorder for durable GPS. Foreground and passive capture attach it before retry. Single and bulk journal writes also check the installation, including the demo batch that saves manual days alongside samples.

The [outbox](../../Where/WhereCore/Sources/Location/LocationOutbox.swift) carries the same observation and data generation across a restart. A generation identifies which set of history is active, so an old retry cannot repopulate a replacement dataset. If an incomplete GPS row reaches the store, range reads omit it and a full export fails until its origin is available.

A storage failure can clear on retry. Two recorders claiming the same sample UUID cannot. Live ingestion and replay report that conflict, keep the stored original and let later valid fixes through. Replay removes the rejected entry from the saved queue. Even an empty queue needs a durable write. Otherwise the next launch can replay a backlog that already drained.

## Where the editor comes from

[SampleCorrectionCoordinator](../../Where/WhereCore/Sources/DataResolution/SampleCorrectionCoordinator.swift) uses the editing installation supplied by Where services for proposals and individual points. [DayJournal](../../Where/WhereCore/Sources/Journal/DayJournal.swift) passes that identity through day and year clears. After admission to the shared history, editing works with automatic recording off.

Review caught two races. A reset could choose its timestamp from a history that changed before the write. Cancellation could also arrive after staging the last revision. The store now verifies that the history used for the decision is still current and checks cancellation before saving. A failed transaction leaves the previous history in place. A day clear and its GPS resets commit together.

The [location](../../Where/WhereCore/Sources/Location/AGENTS.md), [review](../../Where/WhereCore/Sources/DataResolution/AGENTS.md) and [device](../../Where/WhereCore/Sources/Devices/AGENTS.md) contracts describe those boundaries. The exported flight test fixtures still substitute anonymous identities.

## Bringing an old phone forward

This change introduced shared version 3 and [ZIP v9](../../Where/WhereCore/BACKUP_FORMAT.md#version-9-contents). Merge writes into the active generation. Replace starts another under the destination's authority. Both preserve raw motion, correction UUIDs and timestamps, the original device roles and removal records. The destination keeps its own recording choice. The [backup reader](../../Where/WhereCore/Sources/Backup/BackupService.swift) checks the version and required data before restore changes the store.

The owner chose offline conversion on November 20 because all missing history came from one phone. The [upgrader](../../Where/Tools/upgrade-backup.rb) handles supported v1–v8 shapes, including both versions called v7. The released shape has `homeRegionRecords`. Treating it like the older prototype could rewrite valid data. The converter preserves existing IDs and can recover a missing ID from another copy of the same record.

| What the archive tells us | How to fill remaining gaps |
| --- | --- |
| One unambiguous installation appears in the records. | Reuse it, even if the profile still says only “iPhone”. |
| Several installations are possible. | Use `--source-profile` to select the known original ID. Selecting an ID already in history need not add a profile. |
| No usable ID exists. | Supply the original profile with a stable ID, system label, kind, registration time and registration generation. Reuse it for overlapping exports. Conflicting registration details stop conversion. |

A useful boundary changed later. At **v9**, a manual-only v8 archive with Ontario and no corrections needed no GPS mapping. At **v11**, the manual day itself needs an author. The [corresponding regression fixture](../../Where/Tools/Tests/upgrade_backup_test.rb) now supplies the original phone and still checks that `ca-ON` survives. A v9 or later input missing a required GPS origin is malformed even when a mapping is available.

## Recovery

Drain pending fixes on the old build before exporting. The installation's outbox stays outside the ZIP. Keep the original and verify a separate copy with the [upgrade driver](../../.agents/skills/upgrade-where-backup/scripts/upgrade_and_verify.rb). It checks counts, ZIP integrity and the production decoder's ability to read the result and referenced assets. Review corrected its expected profile count when the operator only selects a known ID.

Run `ruby .agents/skills/upgrade-where-backup/scripts/upgrade_and_verify.rb INPUT OUTPUT` from the repository root, adding the [mapping options](../../Where/WhereCore/BACKUP_FORMAT.md#version-11-contents) when needed.

Use onboarding Replace for the old store so incomplete rows stay in the retired generation. Merge and Replace both work on a destination already using the current shape. If restore is interrupted, [BackupCoordinator](../../Where/WhereCore/Sources/Backup/BackupCoordinator.swift) uses the recovery file and import receipt to distinguish rollback from a committed import. Resume cleanup for a committed import. Reapplying Replace would rotate history again.

After the shared minimum advances, recover with a compatible build and the retained export. Keep the minimum and receipt intact. See the [backup contract](../../Where/WhereCore/Sources/Backup/AGENTS.md).

## Execution record and outcome

Work began November 27 on `codex/where-location-provenance` above `41b1b116b`. The original review handoff was `be7c927c7`. The merged PR records further retry fixes and checks.

| Evidence from implementation | Result |
| --- | --- |
| [Ingestion](../../Where/WhereCore/Tests/LocationIngestorTests.swift) and [store](../../Where/WhereCore/Tests/SwiftDataStoreTests.swift) | Conflicting live and queued fixes preserve the original. A failed final outbox write reproduced a replay bug. After the fix, restart left one saved point and an empty queue. |
| [Resets](../../Where/WhereCore/Tests/SampleAttributionResetTests.swift), [history reads](../../Where/WhereCore/Tests/LocationHistoryReaderTests.swift) and [restore](../../Where/WhereCore/Tests/BackupCoordinatorTests.swift) | Tests cover late delivery, cancellation, cutoffs and correction authors. A third installation re-exported both roles and motion after Merge and Replace. |
| Synthetic v8 ZIP upgraded to v9 | The production decoder read one GPS sample, two revisions including a reset, one evidence item and its attachment. Ruby passed 30 tests with 206 assertions. |
| November simulator runs | `./test --no-generate WhereCoreTests WhereUITests` reported 1,641 executed. Core passed 921 after the first fixes. Architecture, host, catalog serialization and Swift formatting checks passed. |
| Later PR checks | Core passed 947 tests after review. Four GPS, outbox and arrival suites passed 65 at `2d89975ac`. ReportReader passed 14 after rebasing. The [final stack run](03-action-attribution.md#execution-evidence) covered the integrated changes. |

[Plan 02](02-device-names.md) used the verified IDs. Physical delivery and schema checks remain in the [rollout handoff](README.md#versioning-and-rollout).
