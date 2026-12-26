# 01. Join the existing history without writing regions

**Status** `blocked` on signed verification · **Depends on** [00 · Import and read](00-verify-setup-decision.md) · [STU-356](https://linear.app/kve/issue/STU-356)

## Summary

Finishing setup from a partially synced region list could overwrite choices made on the first phone.

1. **Skip region editing when any saved row exists.** The new phone still makes its own recording choice.
2. **Save first choices only while the same history is still empty.** If rows arrive, read again instead of replacing them.
3. **Rehearse the flow on signed builds before joining personal history.**

## Joining a history restored on another phone

Phone A restored the backup and uploaded its history to iCloud. You open Where on a fresh phone B. If B finds even one saved region, go straight from theme selection to this phone’s recording choice. Leave the list alone. B can finish setup while more choices arrive without overwriting their order, colors or authors. [US-01 and US-03](README.md#stories-and-requirements)

## Where to make the decision

Previously, only a backup restore skipped region setup. Ordinary setup opened an empty draft. At Finish, a nonempty draft replaced the whole list, so picking just New York could remove Ontario if it had since arrived. [Onboarding flow](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift) · [Draft](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift) · [Store write](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift)

A restore still bypasses the picker. For ordinary setup, Where uses phase 00’s result. If the wait times out or the read fails, setup offers Retry. A single saved row lets B skip both selection and appearance editing. That way, B never builds a replacement list from a partial copy of A’s choices.

The diagram follows ordinary setup. The recording step includes any location permission review. At Finish, check access to the same account, store and generation even when the picker was skipped. If any changed, discard the previous decision and repeat the import and read checks.

```mermaid
flowchart TD
    A["Read saved regions after import (00)"] -->|Failed or timed out| R["Offer Retry"] --> A
    A -->|Any saved row| D["Set up recording on this phone"]
    A -->|No saved rows| P["Show the regular empty picker"]
    P -->|Continue| D
    D --> F{"At Finish, is the same history still accessible?"}
    F -->|No| L["Discard the region draft"] --> A
    F -->|Yes| E{"Any first choices to save?"}
    E -->|No| Z["Finish without writing regions"]
    E -->|Yes| W["Save first choices only if the list is still empty"]
    W -->|Rows arrived| L
    W -->|Saved| S["Finish setup"]
    W -->|Write failed| T["Keep the draft and offer Retry"] --> F
```

## What if the read succeeds but returns no rows?

Open the regular picker without synthesized defaults. Allow Continue with no selection. If the user makes a first selection, check inside the save transaction that the same history is still active and has **no stored region rows**, including unfamiliar IDs. If rows arrived, explain that saved choices are now available and repeat the read without submitting the old draft. This avoids needing an editor that can reconcile two lists for the first trial. A failed write must leave setup incomplete with the draft available for Retry.

During the personal trial, if A has saved choices and B shows the picker, leave it untouched. Check A’s upload and the account on B, then reopen setup. The check at Finish can catch Ontario only if it has already arrived on B. The app does not need a new mode or a synced “regions chosen” flag to support this trial.

## What stays on each phone?

Keep B’s recording decision, permission review and registration. B may publish its own profile and recording status. It must leave A’s choices and unrelated history untouched. The existing compatibility rules may require the first recorder to confirm locally before the store can open. Preserve that ordering and reuse the same store for service assembly. [Launch flow](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) · [Launch contract](../../Where/Guidance/launch.md) · [Compatibility](../../Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift)

A’s explicit Replace skips the picker and restores the archive’s choices. If a location prompt appears, let the person review the result before importing. Resume an interrupted restore from A’s own receipt. B joins through iCloud and must never replay A’s restore. [Setup inventory](README.md#which-icloud-records-affect-onboarding)

## How to check the first trial

- Start B with one saved region, then deliver another during recording setup. Repeat with six choices, an unfamiliar ID alone, missing appearance data and recording on or off. Verify the picker and appearance screens are skipped and observe **zero region writes** through Finish. Compare the raw choices, order, styling, authors and known history on both phones.
- Start with no rows. Finish unchanged, try an explicit first selection, then deliver Ontario between selection and Finish. Verify that the old draft cannot remove Ontario. Test a failed save and a lost acknowledgement without duplicating the write.
- Exercise a foreign import, a timeout and a failed read. Test Retry. Switch accounts, replace the store or reset history before Finish, both with and without a draft. No stale choice can be committed. Preserve the local recording decision on retry.
- Check A’s recording recommendation on B with a recent, stale or removed profile. Exercise recording-only setup, rejoin, demo, headless launch and lockout. Keep the existing confirmation and permission boundaries. [Recommendation](../../Where/WhereCore/Sources/Devices/RecordingOnboardingRecommendation.swift)
- Restore a synthetic archive once on A. Interrupt it immediately after commit and verify recovery. Try B on the same account after A’s upload, then relaunch both. Reserve overlapping Backup Merge tests for [phase 04](04-backup-merge.md).

Use focused tests for delivery order and matching signed Development builds with disposable history for the [rollout rehearsal](../2026-11-29-where-sync-rollout/01-two-phone-trial.md). The fuzzer can follow. [Picker tests](../../Where/WhereUI/Tests/PrimaryRegionSelectionModelTests.swift) · [Onboarding tests](../../Where/WhereUI/Tests/OnboardingFlowModelTests.swift) · [Launch tests](../../Where/WhereUI/Tests/WhereLaunchTests.swift) · [Store tests](../../Where/WhereCore/Tests/PrimaryRegionStoreTests.swift)

## Implementation and verification

The December 12 implementation keeps the [decision](../../Where/WhereUI/Sources/Model/OnboardingRegionDecision.swift) with the account access grant, the open store and the current history. Even reopening the same file gives it a new identity. If compatibility requires a first recorder, Where asks for that confirmation locally before checking regions.

- [x] **Join with saved choices.** The flow tests count region writes through Finish with recording on and off. They cover more than the picker’s five choices, custom and missing appearances, and choices that arrive during setup. A separate store test checks rows with unfamiliar IDs.
- [x] **Save only a first selection.** Continue with no choices writes nothing. A transaction checks the generation and the stored rows again before saving. If Ontario has arrived, Where drops the draft and offers to check again. A failed write keeps the draft. If the save succeeded but its acknowledgement was lost, Retry sees the saved rows and avoids a second write.
- [x] **Handle changes in access.** Review found that a reset can reach B before the new history’s regions do. Where waits for a fresh import when the mirrored history changes. Review also found a pending save could resume while GPS was shutting down. Revocation now cancels setup first. The [compatibility tests](../../Where/WhereUI/Tests/WhereCompatibilityModelTests.swift) exercise both races. The store also rejects a first selection from a removed installation.
- [ ] **Rehearse with matching signed builds.** The owner will run this check separately. Restore the disposable archive once on A and verify the upload. On B, run [the import and idle relaunch checks](00-verify-setup-decision.md#progress-and-recovery) during setup. Finish without importing the archive on B and compare both phones after relaunch. Stop if B shows an empty picker despite A’s saved choices, or if B changes A’s list.

On December 12, all 249 selected tests across 15 suites passed on the iPhone 17 simulator with iOS 27.2. The three snapshot suites passed with recording disabled. We reviewed the empty picker in light and dark mode, on iPad and at the largest text size. The new screens distinguish a failed check from a change in history. The architecture and lint checks also passed.

```sh
./test --skip-architecture --skip-host-tests --only WhereCoreTests/CloudKitImportReadinessTests --only WhereCoreTests/PrimaryRegionStoreTests --only WhereUITests/WhereLaunchTests --only WhereUITests/WhereCompatibilityModelTests --only WhereUITests/OnboardingFlowModelTests --only WhereUITests/DeveloperOnboardingModelTests --only WhereUITests/PrimaryRegionSelectionModelTests --only WhereUITests/WhereFlyoverCatalogTests --only WhereCoreTests/DeviceRecordingControllerTests --only WhereUITests/WhereResetTests --only WhereUITests/OnboardingImportRecoveryModelTests --only WhereCoreTests/RecordingOnboardingRecommendationTests --only WhereUITests/DemoModeTests --only WhereCoreTests/WhereServicesTests --only WhereCoreTests/LocationIngestorTests
./test --snapshots --skip-architecture --only WhereUISnapshotTests/OnboardingViewSnapshotTests --only WhereUISnapshotTests/DeveloperOnboardingViewSnapshotTests --only WhereUISnapshotTests/RegionPickerViewSnapshotTests --record never --review
./test --architecture-only
./swiftformat --lint
./xcstrings --lint
./sf-symbols --lint
```

## Resume point

Record the signed results here before connecting personal history. Keep [editing existing choices](01a-explicit-region-edits.md) and [deselection](02-retain-deselected-regions.md) separate. Leave region settings unchanged on both personal phones until those paths are verified.
