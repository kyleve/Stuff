# 01. Restore on A, then join from B

**Status** `blocked` pending a signed rehearsal with disposable data · **Depends on** [onboarding phases 00 and 01](../2026-11-29-region-selection/README.md#before-connecting-b-to-personal-history) · [Rollout scope](README.md#scope-and-decisions)

## Summary

Restoring the same backup on both phones could replace history that the first phone already uploaded.

1. **Rehearse on signed builds with disposable data first.** Personal history must wait for verification and authorization.
2. **Restore once on phone A and let B join after upload.** This applies only to the first upload to an empty account.

## When this checklist applies

Use this checklist for the first upload to an empty account, when only phone A has Where history. Restore the backup once, on A. When A has uploaded the restored history, B can join the same account without choosing regions again. **If the phones already share history, leave both installations in place.** Repeating Replace would start a new history for the account.

## Before using personal history

Check the [two onboarding changes](README.md#what-needs-to-land-first) on signed Development builds with disposable data. Give the test backup New York, Ontario and a known day. Rehearse the sequence below with a separate test account and installations, keeping the original phone’s data out of the rehearsal.

- Confirm B can reopen setup while A is idle. A failed read, an unmatched import or a timeout must never turn into a request to recreate missing choices. Check Retry after a failure or timeout.
- With saved regions, verify B skips the picker and makes zero region writes through Finish. Observe the [region write path](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) directly. Seeing the same list afterward could hide a redundant write.
- With a genuinely empty selection, check the ordinary picker still works. Continuing without choosing anything must leave the stored selection empty.

## 1. Verify the backup before removing the old installation

Let A save pending GPS fixes. The ZIP excludes that queue. Save the original export and installation ID outside the app before deleting Where. Avoid new writes after exporting. If new history arrives, export and verify again.

Check the candidate build’s [account version](../../Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) and [backup format](../../Where/WhereCore/BACKUP_FORMAT.md#version-12-contents). The reviewed build uses v6 and v12 respectively. Work on a copy and [upgrade it offline](../../.agents/skills/upgrade-where-backup/SKILL.md) if the format is older or it has the [prototype device-name table](../../Where/WhereCore/BACKUP_FORMAT.md#version-10-contents).

Test the copy by [restoring it](../../Where/WhereCore/Sources/Backup/BackupCoordinator.swift) into an isolated local-only store with that build. A readable archive can still fail to save. Reopen the store and check record counts, original authors and evidence files. Note a few known days and the saved regions, including order and appearance, to check later. **Keep the original installation until verification succeeds.**

## 2. Restore once on a fresh A

After verification, remove the old installation and install the local-only Development build on A. In onboarding choose the verified archive and **Replace**. This path skips region selection. Choose recording On for A and verify Always location access. A needs both to publish the required account version when it first connects to the empty account. Historical records keep their original device IDs even if the new installation gets a different one. [Onboarding restore](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift) · [Backup behavior](../../Where/WhereCore/Sources/Backup/AGENTS.md)

Check the restored days, evidence and regions after relaunch. If setup was interrupted, follow [restore recovery](../2026-11-20-where-device-attribution/01-location-provenance.md#recovery) before trying again. Repeating a committed Replace would start a new history.

## 3. Let A publish and upload first

Check the intended account, Development container, App Group and build. If unexpected Where history is present, stop and investigate before writing.

Install the matching [Where Dev download from InstallerKit](../../Where/DISTRIBUTION.md) **over the restored installation**. That build syncs with Development iCloud and keeps the [same App Group store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift). If installing from the repository instead, use `./Where/install --cloudkit --no-launch --device <device>`. The [installer](../../Where/install) skips automatic launch, but the build uses iCloud on later launches, including in the background. [Build selection](../../Where/Where/Sources/WhereBuildEnvironment.swift)

Open A. Confirm it still has the restored history and has published the expected account version. Use CloudKit Console to check the Development account’s private database for a known day and any saved regions from the restored history. Publishing the version alone says nothing about whether the data arrived. If the upload is unconfirmed, wait before starting B. [Device guide](../../Where/Where/README.md#cloudkit-rollout-and-device-validation) · [Apple’s sync timing](https://developer.apple.com/documentation/technotes/tn3163-understanding-the-synchronization-of-nspersistentcloudkitcontainer)

## 4. Let a fresh B join through iCloud

Use the same iCloud account and matching CloudKit-enabled build. Do not import the ZIP on B. Wait for an import into B’s open store and a successful read. When saved choices exist, B goes straight to device setup. If the wait times out or the read fails, use Retry.

If the backup had choices and B shows an empty picker, leave it untouched. Check A’s upload and the account on B, then reopen setup. If A genuinely had no saved choices, continue unchanged.

Confirm B’s recording choice independently. After relaunch, compare both phones with the verified backup. Check the known days, evidence and region order, colors and symbols. Give the new installations distinct names. Confirm B sees A’s current profile and A sees B’s new profile. This checks the return direction without editing shared history. Older profiles can remain linked to historical records.

If data disappears or an incompatible installation can still open history, pause writes on both phones. Retain the original ZIP and the sequence of events. Avoid Reset and another Replace while investigating. Either can change which history the entire account sees.

## Progress and resume point

The [import check](../2026-11-29-region-selection/00-verify-setup-decision.md#progress-and-recovery) and [setup fix](../2026-11-29-region-selection/01-safe-onboarding.md#implementation-and-verification) have passed simulator tests. Resume with the signed rehearsal above. Record the build, account environment, observed results and any missing evidence for each run.

- [ ] Verify the two onboarding changes on disposable data.
- [ ] Once authorized, verify the personal backup, restore A and confirm the upload.
- [ ] Join B and compare both phones after relaunch. Leave [shared edits](README.md#what-can-wait) for later.
