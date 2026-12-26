# 02 — Name devices during setup and in history

- Status: complete
- Depends on: [01 · GPS capture and correction](01-location-provenance.md)
- [Series overview](README.md)
- Merged in [#575](https://github.com/kyleve/Stuff/pull/575) as `1dac18cbd` on December 2, 2026

## Summary

A model label alone cannot tell two identical phones apart in history.

1. **Name a device during setup or later in Devices.** A blank name uses the model suggestion.
2. **Show the current name on earlier activity.** Renaming leaves the installation ID intact and keeps no name history.

## Two phones with the same model name

Two phones can both say “iPhone”. Even “iPhone 15 Pro” may describe both of them. The owner can call one **Travel Phone** during setup and rename it later in Devices. Historical labels follow the new name. The installation ID still distinguishes the two phones if the owner gives them identical names.

This covers [US-01 through US-03](README.md#user-stories) and [R-01, R-02, R-06 and R-07](README.md#requirements). The [owner's answers](README.md#questions-and-resolutions) explain the fallback. The [scope boundaries](README.md#scope-boundaries) keep recording consent local.

## Why the name lives on the profile

The November implementation stored separate synced events for hardware and nicknames. That could reconstruct more history than a device label needs. On December 2 the owner accepted the cost of a simpler rule. Concurrent renames can overwrite one another, and the current profile cannot tell us who renamed the device or what it used to be called.

The merged [profile](../../Where/WhereCore/Sources/Devices/RecordingDeviceProfile.swift) has an optional raw model identifier and an optional nickname. The registration identity stays stable. A reader looks up that profile using the recorder or editor ID from [01](01-location-provenance.md). This also works for removed installations. A point that arrives first keeps its ID until a name is available.

## Steps

A suggestion starts on the local device. Once registration succeeds, the synced profile supplies the name on every installation.

### Suggest a name and remember the owner's choice

[Setup](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift) offers the name alongside the local recording choice, including when restoring or rejoining. Accepting the suggestion or leaving the field blank selects the model fallback. A custom name seeds registration. Simply displaying setup or exploring demo data must leave real registration untouched.

The [installation file](../../Where/WhereUI/Sources/Launch/InstallationRecordingContextStore.swift) holds the local identity and initial choice outside backups. The [controller](../../Where/WhereCore/Sources/Devices/DeviceRecordingController.swift) uses the initial nickname only on first registration. Otherwise reopening the app could undo a rename or bring back a nickname that another device cleared. This applies with automatic recording off.

### Resolve the same label everywhere

[Devices in Settings](../../Where/WhereUI/Sources/Settings/DeviceSettingsRowModel.swift) and historical lookups use [RecordingDeviceName](../../Where/WhereCore/Sources/Devices/RecordingDeviceName.swift). Here is how clearing a nickname changes four example profiles.

| Information on the profile | With the nickname | After clearing it |
| --- | --- | --- |
| Known identifier `iPhone16,1` | Travel Phone | iPhone 15 Pro |
| Unrecognized identifier `FutureTablet99,1` | Home iPad | FutureTablet99,1 |
| Older profile with only the system label “iPhone” | Old Phone | iPhone |
| Neither identifier nor usable system label | Spare | Localized generic device label |

The lookup trims nicknames and treats a name equal to the model suggestion as the fallback. Saving the identifier lets each reader localize known models. At merge the lookup covered 136 identifiers and 83 product labels. Several identifiers can describe the same product.

### Restore a profile that may already exist

Shared version 4 and [ZIP v10](../../Where/WhereCore/BACKUP_FORMAT.md#version-10-contents) introduced the profile fields. The offline converter folds old name events into the current value. Highest revision wins, with event UUID breaking ties. A winning clear matters. Searching only for the last nonempty name would bring an old nickname back. Keep the original ZIP if the earlier timeline matters.

A generic “iPhone” cannot reveal the original hardware. The optional `--device-models` map uses the installation UUID to fill that gap. It must agree with any known hardware. If old name events lack their target profile, a matching full `--source-profile` can recover it. Conversion stops if a name still has nowhere to go. Even a development archive marked current can need conversion if it contains the old metadata table.

Merge and Replace can fill missing hardware on an existing registration. An overlapping profile takes the archived nickname, including a clear. Device removal preserves the historical label. Account reset and Replace clear nicknames when rotating history, and Replace then applies the archive's profiles. These distinctions matter when restoring an old ZIP after a recent rename.

## Execution record

| Check during implementation | Evidence |
| --- | --- |
| [Registration](../../Where/WhereCore/Tests/DeviceRecordingControllerTests.swift) and [restore](../../Where/WhereCore/Tests/BackupCoordinatorTests.swift) | Eight Core and UI suites passed 168 simulator tests. They cover interrupted setup, remote rename and clear, removal, and restoring onto an existing generic phone profile. Review also covered blank identifiers. |
| [Onboarding](../../Where/WhereUI/SnapshotTests/__Snapshots__/OnboardingViewSnapshotTests/onboarding.PhoneRecordingChoice_iPhone.png) and [Devices](../../Where/WhereUI/SnapshotTests/__Snapshots__/DevicesSettingsViewSnapshotTests/devices.Default_iPad.png) | Both snapshot suites passed against 44 references with snapshot recording disabled. The PR also documents the suggested name wrapping at the largest accessibility size. |
| [Offline conversion](../../Where/Tools/Tests/upgrade_backup_test.rb) | Ruby passed 34 tests with 242 assertions, including recovery of orphaned names. The production v10 reader opened a synthetic v9 conversion with two profiles, a rename and clear, a phone fix, a tablet correction and an attachment. |
| Restore progress integration | BackupCoordinator and OnboardingFlowModel passed 26 tests. A profile with a nickname counts once in progress. An empty restore still completes. |

## Resume point

[Plan 03](03-action-attribution.md) incorporated the revised profile design checked at `856b08823`. It carries authors on other saved actions. The owner deferred the [physical sync check](README.md#versioning-and-rollout).
