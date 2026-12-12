# 01. Check a signed build before connecting the second phone

**Status** `blocked` for personal history · **Depends on** [onboarding phases 00–02](https://github.com/kyleve/Stuff/pull/627) · [Rollout assessment and scope](README.md#scope-and-decisions)

Only your first phone has Where. Rehearse the switch using two disposable installations, Test A and Test B, before connecting the second personal phone. The build has to show that setup preserves A’s choices and both devices receive the expected history. Today setup can delete a region the user never intended to remove. [Why onboarding comes first](README.md#what-needs-to-land-first)

Apple schedules imports and exports through system services after the local save. Only a signed trial can show how that plays out on the two devices. Record the revision, starting state, order of actions and observations on each phone. A timed-out import is inconclusive. [Device guide](../../Where/Where/README.md#cloudkit-rollout-and-device-validation) · [Apple TN3163](https://developer.apple.com/documentation/technotes/tn3163-understanding-the-synchronization-of-nspersistentcloudkitcontainer)

## Rehearse with disposable data

Leave the original installation on the personal phone untouched. Give Test A synthetic history and start Test B fresh. Use a separate, disposable iCloud account shared by the test installations. Check both local stores and the account before enabling sync so personal history cannot be uploaded to the test account.

Reset and backup Replace start a new generation, the set of records Where considers current across the account. Even an experiment with one synthetic row can hide other history in that account. The Development App Group only isolates local storage.

Use matching signed Development builds for the ordinary trial. Before installing, check the device, account, local data, build revision, Development container, App Group and data version. When the test calls for switching a phone to iCloud, run `./Where/install --cloudkit --no-launch --device <device>` from the repository root. The [installer](../../Where/install) skips its automatic launch, but the build will still use iCloud on subsequent launches, including in the background. [Build selection](../../Where/Where/Sources/WhereBuildEnvironment.swift)

A recorder with local consent On and Always permission can publish the account’s required version when the control record is missing or older. A viewer can use a matching version. For example, a v5 reader that sees v6 must update because it could drop a newly supported country such as France. Exercise version propagation, incompatible builds, account changes, offline relaunch and entry with and without a foreground UI. Verify the share extension, intents and widgets respect lockout. [STU-333](https://linear.app/kve/issue/STU-333) · [STU-334](https://linear.app/kve/issue/STU-334) · [Device acceptance](../../Where/Where/README.md#cloudkit-rollout-and-device-validation)

### What should happen during setup?

1. While Test A is local-only, give New York and Ontario distinct colors and put them in a known order. Switch A to iCloud, confirm its records survive, then open Test B. Confirm B discovers A and lets you choose B’s own recording setting.
2. Check that a failed read or import timeout offers Retry. A completion from a different store must leave B waiting. Relaunch setup while A makes no changes. After a successful import and read, verify the order, colors and symbols. Repeat with a genuinely empty account and check that B can continue with an empty selection.
3. Continue unchanged and verify zero region writes at Finish. For example, put a breakpoint on the [store’s region write](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) and any new write path added for the picker. The onboarding flow should reach neither. An identical list afterward could hide an unnecessary rewrite.
4. In a separate run, change one color while a third region arrives. Both changes must survive. Remove Ontario, check that it leaves both primary lists and confirm that past and new GPS visits there still count as Ontario.

### What should arrive on each phone?

1. Make a known change in each direction. Disconnect B, edit different days, reconnect and relaunch. Check both original edits, both device profiles, region order and appearance, and each phone’s own recording consent.
2. While offline, edit the same note on both phones at different times. Check that the later original UTC edit and its author survive, including when the earlier change arrives last. For equal edit times both phones should pick the same winner. Record the order you can actually observe.
3. Repeat with overlapping synthetic days and different region settings. If both phones replace the same day with incompatible choices, record both outcomes. The winner is still an [open question for shared edits](https://github.com/kyleve/Stuff/pull/627). Keep that case off personal data.
4. With recording off on B, correct a GPS sample that A recorded. Once both phones show the correction, export a backup from each. The screen does not identify the editor. In **both** exports, find the same sample and correction. Check that the sample’s `recordingDeviceID` identifies A and the correction’s `changedByDeviceID` identifies B. [GPS and correction fields](../../Where/WhereCore/BACKUP_FORMAT.md#version-9-contents)

## Decide whether to connect the personal phones

Switch back to the personal scenario. Here A is the original phone and B is the second phone. Keep the test installations and their data separate.

For [US-01 and R-01](README.md#scope-and-decisions), retain the results for the exact build and account environment tested. Keep B off personal history if any of the [three onboarding checks](README.md#what-needs-to-land-first) is missing or a required delivery is still unconfirmed. An unresolved whole-day conflict keeps that operation out of the trial. Verify the [additional editing paths](README.md#which-later-operations-need-their-own-checks) before including them.

### Protect phone A’s history

Before exporting, let the old build save every pending GPS fix. The ZIP omits the queue, so a visit still waiting there would be missing after a restore. Keep the original ZIP and A’s installation identity. The upgrader can use that identity to fill in missing authors when all the history came from A.

The reviewed build uses [account model v6](../../Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) and reads [backup v12](../../Where/WhereCore/BACKUP_FORMAT.md#version-12-contents). Phase 02 may change those versions to preserve deselections. Check the candidate build’s actual versions before preparing the backup.

Work on a copy. Use the [offline upgrader](../../Where/Tools/upgrade-backup.rb) if the archive predates the candidate’s format or contains the [prototype device-name event table](../../Where/WhereCore/BACKUP_FORMAT.md#version-10-contents). Load the copy through that build’s production reader into an isolated store. Check the records, evidence bytes and authors before changing A. Stop if conversion is unsupported or validation fails.

Upgrading the ZIP leaves the live store untouched. If A’s records already have the required authors and use the current layout, keep the store in place and skip the restore.

If the live records need conversion, first confirm you have a local-only installation that can open [onboarding restore](../../Where/WhereUI/Sources/Settings/AGENTS.md). Stop if there is no safe destination. Resetting A to reach onboarding would erase its data and installation context.

Follow the [recovery procedure](../2026-11-20-where-device-attribution/01-location-provenance.md#recovery) to restore the verified copy with **Replace** during local-only onboarding. Check the restored records before enabling iCloud. If you restored to a different installation, use that verified installation as A from here on. Keep the original unconverted store offline.

### Start with an unchanged picker

After the rehearsal passes and A’s backup is verified, check the intended iCloud account and Development container before enabling sync on A. Confirm that A’s history survives and the account version is compatible. Then open B, wait for A’s choices and continue unchanged. Compare known days, regions and device profiles on both phones after relaunch. Keep destructive checks on the disposable account.

If history disappears, a device removal cutoff is ignored or a blocked installation exposes history, pause writes on both phones. Retain the original backups and record the sequence before attempting recovery. If a restore was interrupted, check the [recovery procedure](../2026-11-20-where-device-attribution/01-location-provenance.md#recovery) before repeating it. A second Replace would start another generation.

## Progress and resume point

As of December 12, 2026, the [setup fix](https://linear.app/kve/issue/STU-356) still needs implementation and signed verification. Start with the import check in [phase 00](https://github.com/kyleve/Stuff/pull/627). Keep results from the rehearsal separate from any later personal trial.

- [ ] Record the signed builds, setup results, compatibility checks and both exported author IDs for the synthetic case.
- [ ] Record whether the evidence supports connecting B, including any checks still outstanding.
- [ ] Once authorized and safe to proceed, verify the backup and record the result on both personal phones.
