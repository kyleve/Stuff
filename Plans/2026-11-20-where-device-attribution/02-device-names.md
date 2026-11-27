# 02 — Name devices during setup and in history

- Status: executing
- Depends on: [01 — Location provenance](01-location-provenance.md). Build on its delivered archive format and shared-data history entry.
- Shared context: [Overview](README.md)

## Deliverable

During setup, Where offers a model name such as **iPhone 15 Pro**. The owner can accept it or enter **Travel Phone**. An unfamiliar model displays its hardware identifier. Clearing a nickname in Settings restores the model label. Existing historical device labels use the latest saved name, including after removal. These behaviors apply with recording Off. [Owner decisions](README.md#questions-and-resolutions)

## User stories and requirements

| [Story](README.md#user-stories) | [Requirement](README.md#requirements) | Contribution |
| --- | --- | --- |
| US-01 | R-01 | Offer an editable model-based name on fresh setup, restore and rejoin. |
| US-01, US-02 | R-02 | Resolve a trimmed nickname, then the familiar or raw model label. Two identical names can belong to distinct installation IDs. |
| US-03 | R-06 | Enrich an old profile through the external upgrader and keep its immutable fields intact on Merge and Replace. |
| US-02 | R-07 | Provide a shared ID-to-name lookup for existing device labels and for checking capture and author roles through Core. |

## Context and design

On December 2 the owner chose two fields on the synced installation [profile](../../Where/WhereCore/Sources/Devices/RecordingDeviceProfile.swift). The hardware identifier comes from the device. The optional nickname holds the owner's current choice. Concurrent nickname edits may resolve to the last write. A saved GPS point or correction continues to identify its author by installation ID when the owner changes the name.

```mermaid
flowchart LR
    Setup["First registration"] --> Profile["Profile with device ID, hardware identifier and nickname"]
    Settings["Rename or clear"] --> Profile
    Profile --> Label["Nickname, otherwise localized model or raw identifier"]
    History["Recorder or editor ID"] --> Profile
```

## Steps

1. Store the raw hardware identifier and optional nickname on each installation profile. Preserve the installation ID, kind and registration date. An existing generic profile can acquire its original phone's hardware identifier.
2. Use a local, localized model lookup. For example, `iPhone16,1` displays as “iPhone 15 Pro”. An unknown identifier displays verbatim. A historical profile without a known identifier can still display its recorded system name.
3. Offer the suggested name in onboarding and save a custom name on first registration. Subsequent launches preserve the current profile nickname, including a rename or clear from another device. Local recording consent stays in the backup-excluded installation context.
4. Update the nickname directly in Settings. Clearing it restores the model label. Names for retained history include removed devices.
5. Ship shared-data version 4 and backup format v10. Convert older archives offline, fold nickname revisions into the current value (including a clear), and preserve existing device IDs, removals, captures, corrections and assets. An operator can supply the original phone's model when the archive lacks its identifier.

## Acceptance and verification

- Accept the suggested name or enter a custom name. Reopen after a remote rename or clear with recording off. Repeat registration of an existing profile.
- Rename one of two devices with identical model labels. Verify that historical recorder and editor IDs still resolve independently after removal.
- Check the onboarding and Devices snapshots for known and unknown hardware and accessibility text sizes.
- Upgrade a synthetic archive, inspect the resulting profile and import it with Merge and Replace. Confirm that archived names and device IDs survive re-export and that destination recording consent stays local.

## Execution record

The November naming implementation used separate synced events for hardware and nicknames. The December review replaced that design with profile fields. [PR #575](https://github.com/kyleve/Stuff/pull/575)

The December verification upgraded a synthetic v9 ZIP with two profiles, a rename and a clear, a GPS fix recorded by one device, a correction authored by the other, and an attachment. The production v10 decoder opened it. Both screen snapshot suites passed against their 44 existing references. Review also added coverage for blank hardware identifiers and recovery of orphaned nickname history using an explicitly supplied source profile.

The eight selected Core and UI suites passed 168 simulator tests. The offline converter passed 34 tests with 242 assertions.

## Resume point

Verify the dependent [action attribution PR](https://github.com/kyleve/Stuff/pull/577) with the revised profile and archive. The owner deferred the physical two-device CloudKit exercise.
