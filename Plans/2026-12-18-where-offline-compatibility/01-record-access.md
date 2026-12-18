# 01 — Protect every record a save can affect

- Status: complete
- Depends on: None
- [Overview and decisions](README.md#what-must-be-known-locally) · [STU-379](https://linear.app/kve/issue/STU-379)

Someone should be able to recolor New York without deleting a region saved on their other phone. This step gives the store a uniform way to reject a read or an entire transaction that would lose meaning. It leaves the existing startup checks in force. A returning user can still be asked to connect to iCloud at launch until the later steps ship.

## A save can delete an unseen row

A v6 phone opens Settings with only New York selected and edits its color. Before Save, the other phone adds France with a hypothetical field requiring v7. The first phone knows the country but cannot safely interpret this record. Its editor still contains only New York. [Settings](../../Where/WhereUI/Sources/Regions/RegionsSettingsDraft.swift#L45-L48) submits that complete draft. [The store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L2442-L2469) deletes any row missing from the submission.

**Illustrative replay** of the same save on the v6 phone. Both versions of the code see the same two rows on disk.

| Operation | Checking only the submitted values | Checking the affected records |
| --- | --- | --- |
| Build the save | France is missing from the list | Inspect the stored rows including France |
| Apply the replacement | Delete France by omission | Reject before committing either change |
| Reopen on a compatible phone | Only recolored New York | Both original choices and appearances |

This test uses a future minimum on the France row even though today's build knows France. It isolates format compatibility from catalog fallback. A stale edit between two fully compatible clients is a separate question.

## Deliverable and boundaries

The [WhereStore](../../Where/WhereCore/Sources/Persistence/WhereStore.swift) API already returns values and throws errors. Keep features on that API. Inside [SwiftDataStore](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift), introduce a common record contract and checked access to the transaction's context. A typed incompatibility reports the required **data** version without embedding personal contents. Make it distinguishable from absent, malformed or empty data.

A single minimum covers lossless reading and writing for this release. It is separate from the installed build, the account-wide requirement and the [archive format](../../Where/WhereCore/Sources/Backup/BackupArchive.swift). A later feature needs to justify splitting those permissions.

## Steps

### 1. Make requirements part of the stored data

In WhereCore's `Sources/Compatibility` and `Sources/Persistence`, reuse `DataModelVersion` and define how each persisted model supplies its stored minimum and the minimum its outgoing values require. A proposed additive optional integer is decoded into the checked domain type. Reject nonpositive, malformed or unplaceable evidence before constructing a version. Test an unknown positive future version without consulting the local translation catalog.

For the initial cutover, all supported readers understand today's v6 data. Freeze 6 as the conservative compatibility baseline for today's understood shapes. A missing field on an otherwise valid pre-cutover shape means that fixed legacy baseline. Never interpret absence as the running version. A new incompatible shape must carry an explicit requirement. If it can arrive without one and look valid, stop and redesign the representation or require an account-wide upgrade before allowing that shape. Do not rewrite all existing data on launch.

Cover all types registered in `inspectorModelTypes`. Keep a coverage test comparing the registry with the checked types. Use raw fixtures with a compatible, future, missing and invalid minimum in each family. Also create a temporary on-disk store with the actual pre-change v6 schema, close it, then reopen it with the additive schema. Verify the old data survives a read and edit. An empty field in a new store cannot test migration.

| Family | What must still work |
| --- | --- |
| Generation graph and backup import receipts | Check graph records before resolving heads. A newer receipt cannot be mistaken for an interrupted import that never saved. |
| Profiles and device removals | Preserve cross-generation evidence, including removal from an older generation. |
| Samples, attribution revisions, evidence, manual days, dismissals, tracked regions, planned stays, home regions and check-ins | Preserve existing generation membership. Check metadata before conversion, merging duplicates or reaching a blob. |

### 2. Check the records used by a decision

Route production fetches through a common checked accessor, including generation resolution, filtered queries, direct field reads, blob access and existence tests. Keep inspection of raw version evidence private to persistence. Never implement compatibility with a predicate that filters out higher versions or a decoder that returns nil for them.

A date predicate can miss a future record whose date representation changed. Cover that with a requirement check across the relevant family and scope before relying on the predicate. For immutable history required to determine scope, validate that history first. Prefer a simple correct scan initially. Measure it on a representative synthetic year before introducing caching. [03](03-offline-launch.md) adds whole-store admission and any incremental optimization. This step alone cannot declare all history safe.

### 3. Protect every write inside the transaction

Keep `perform` as the only commit owner. Inspect existing rows before mutation, including rows to be deleted, superseded, deduplicated or hidden by rotation. Set the outgoing minimum to at least the maximum of the preserved requirement and the content's requirement. Verify new, modified and deleted records at the outer save using their original requirements where applicable. Include a production path that cannot accidentally call unchecked bulk deletion.

Keep [history conflict detection](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L996-L1048) through save. Start protection before the first compatibility-sensitive read, including generation resolution, and discard the transaction on a crossing commit. Exercise the window between the final history check and the actual save in [02](02-protocol-evidence.md). An adjacent check alone cannot guarantee exclusion of another process. No rollout relies on such exclusion until demonstrated.

This guard protects what the local store can see. A different phone can change the same row while this one is offline. Even a perfectly checked local delete could later erase a higher-version edit during sync. [02 tests the disconnected case](02-protocol-evidence.md#what-if-both-phones-edit-the-same-row) before we can rely on the representation across devices.

Check [backup export and both import strategies](../../Where/WhereCore/Sources/Backup/BackupCoordinator.swift), including receipt recovery, nickname clearing, blob-only edits and replacement. Export fails visibly before advertising a complete file if unsupported data is involved. Restore derives requirements from validated values only when lossless. Keep archive v12 unchanged for derivable metadata. Stop before shipping a non-derivable requirement and revise the archive and external upgrader under the [backup contract](../../Where/WhereCore/Sources/Backup/AGENTS.md).

### 4. Make omissions visible to maintainers

Add regression coverage next to [SwiftDataStoreTests](../../Where/WhereCore/Tests/SwiftDataStoreTests.swift). Seed rows using a second context as in `partialCloudAuthorsFailRawBackupReads`. Assert raw contents from an independent context after rejection, including the original version. Verify no partial notification, false successful backup or share attachment. Exercise nested transactions and rollback if a caller catches an inner failure. A rejected mutation must poison the outer save or have staged nothing.

Narrow [WhereCore's rule keeping compatibility metadata outside SwiftData](../../Where/WhereCore/AGENTS.md#L22) to allow per-record requirements. Keep account authority and admission receipts outside the store in this step. Document the API in its [README](../../Where/WhereCore/README.md). Keep [existing transaction ownership](../../.bumper/RULES.md). If static enforcement is needed, update the invariant, implementation, catalog and mutation tests together. Reconcile any change to serialization with [StorePerformSerialization](../../Where/Specifications/StorePerformSerialization/README.md).

## Acceptance and verification

Run from the repository root after authorization, following [Where testing](../../Where/Guidance/testing.md), [Core test guidance](../../Where/WhereCore/Tests/AGENTS.md) and the [test skill](../../.agents/skills/running-tests/SKILL.md). Use temporary stores. Never exercise tests against personal history.

| Requirement | Command or inspection | Required observation |
| --- | --- | --- |
| R-02, R-03, R-05 | `./test --only WhereCoreTests/SwiftDataStoreTests --only WhereCoreTests/StoreRemoteChangeSourceTests` | All registered types covered. Known edits preserve requirements. An unsupported item cannot disappear behind a filter or a duplicate. The worked example and interrupted transaction leave raw contents intact. |
| R-04, R-08 | `./test --only WhereCoreTests/BackupCoordinatorTests --only WhereCoreTests/BackupServiceTests --only WhereCoreTests/SharedEvidenceWriterTests` | Compatible data round-trips through Merge and Replace with original attribution. Unsupported inputs or existing rows cannot cause partial replacement, receipt loss or a saved share. |
| X-01–04 | Inspect the diff against the [exclusions](README.md#not-required-and-explicitly-avoided). Run `./test --architecture-only`, `./test WhereCoreTests` and `./swiftformat --lint`. | Existing ownership and tests pass. No access change, mandatory backfill, incompatible payload or production deployment. |

## Recovery and handoff

Keep this groundwork off distributed builds until [04](04-device-publication.md). The [Development channels](../../Where/DISTRIBUTION.md) share real history. Keep implementation commits off `main` and the PR free of `installable` until cutover, unless an equivalent release guard is in place. This restriction concerns executable changes. A failed local test can be rerun with a new temporary store. Never repair a failed check by lowering a version or clearing user history. After real writes, permit rollback only to a build that preserves all written data. A schema or import failure blocks release and needs a forward fix.

[US-02 and US-04](README.md#user-stories) drive R-02, R-03, R-05 and R-08. US-01 also depends on R-04. [Requirements](README.md#requirements) and [Q-05](README.md#q-05) record the owner's December 18 decision to centralize protection. The v6 baseline and API shape are proposed engineering choices.

## Progress and resume point

- [x] Add the version contract and the pre-change schema fixture.
- [x] Route reads through checked access.
- [x] Protect complete transactions and exercise backup and share callers.
- [x] Record test counts, measured scan costs, findings, review and publication.

December 18 · [PR #738](https://github.com/kyleve/Stuff/pull/738), proposal `24250e0e-16fe-4a79-a189-a61848be3877`. Added optional minimums to all 13 registered models. The first focused store and remote-change command above passed 68 tests on iOS 27.2, including migration of the pre-change v6 file, after correcting a test harness initializer. [Schema and fixture](https://github.com/kyleve/Stuff/commit/56aac2094f6a) · [Checked reads and writes](https://github.com/kyleve/Stuff/commit/d85cb1241805e7e2dfcadcf45f545f94d472c21a) · [Implementation PR #738](https://github.com/kyleve/Stuff/pull/738).

[CheckedRecordContext](../../Where/WhereCore/Sources/Persistence/CheckedRecordContext.swift) validates selected rows before decoding and checks the full relevant scope before relying on a filter. The query asks SwiftData for every invalid or newer minimum, then checks scope. No requirement cache survives the operation. Every changed or deleted existing row must have been checked. Outgoing values keep the maximum of prior, current and required versions. A caught nested error aborts the shared transaction. Existing account verification and archive v12 remain intact.

[Store coverage](../../Where/WhereCore/Tests/StoreRecordCompatibilityTests.swift) includes the registry, SQL queries on all 13 families, old-file migration, an out-of-range future day, replacement by omission, blob-only writes, a superseded generation, global removals, receipt handling, rotation and rollback. [Duplicate rejection](../../Where/WhereCore/Tests/SwiftDataStoreTests.swift) checks raw rows and notification silence. [Backup](../../Where/WhereCore/Tests/BackupCoordinatorTests.swift) and [sharing](../../Where/WhereCore/Tests/SharedEvidenceWriterTests.swift) exercise caller-visible failures. Review found two additional hazards. Validate region authors before deleting anything, and never report rollback for an unrelated commit crossing the post-save generation fetch. The new nested-error regression first reproduced the partial deletion and passed on a full rebuild.

**Measured cost** on the same iPhone 17 / iOS 27.2 Simulator, Debug, Xcode 27.2. Seed a temporary disk store with 8,760 hourly v6 samples beginning January 1, 2025 UTC. Time four calls to `samples(in:)` for the first 24 hours, validating 24 hits each. The temporary timing probe was removed. These small samples describe this machine only.

| Requirement check | Four elapsed times (ms) | Median |
| --- | --- | ---: |
| Materialize the family | 120.86, 114.78, 115.60, 112.38 | 115.19 ms |
| Query unsupported minima first | 31.81, 24.47, 24.03, 24.00 | 24.25 ms |

The measured median fell by 79%. An index or cross-operation cache would need separate evidence.

On December 18, `./test --no-generate --only WhereCoreTests --only WhereUITests/WhereCompatibilityModelTests --only WhereTests/WhereRuntimeActivityTests` included every suite above. The [final source run](https://github.com/kyleve/Stuff/commit/ebdf79494c0166b60a5634cf02a0363ee1cafff1) reported 1,054 WhereCore, 26 UI and 8 runtime tests in Swift Testing. No unexpected failures. The [known preservation failure](../../Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift) belongs to 02. The rerun also confirmed that temporary store cleanup no longer produced SQLite warnings. The separate `./test --architecture-only` check passed. `./swiftformat --lint`, `./sync-agents`, `./sync-agents --check`, `./tla-check --list` and both `./tla-check StorePerformSerialization` cases passed. The gate and its single owner are unchanged.

**This guard cannot arbitrate a competing commit inside SwiftData's save.** [02 reproduced data loss](02-protocol-evidence.md#automated-findings) in that interval. Keep this groundwork off distributed builds.
