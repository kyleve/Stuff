# 01. Join the existing history without writing regions

**Status** `outline` · **Depends on** [00 · Import and read](00-verify-setup-decision.md) · [STU-356](https://linear.app/kve/issue/STU-356)

Phone A restored the backup and uploaded its history to iCloud. You open Where on a fresh phone B. If B finds even one saved region, go straight from theme selection to this phone’s recording choice. Leave the list alone. B can finish setup while more choices arrive without overwriting their order, colors or authors. [US-01 and US-03](README.md#stories-and-requirements)

## Where to make the decision

Today `OnboardingFlowModel.continueAfterThemeSelection()` skips the region picker for a backup restore. Ordinary setup always opens an empty draft. At Finish, a nonempty draft replaces the whole list, so picking just New York can remove Ontario if it has since arrived. [Onboarding flow](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift) · [Draft](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift) · [Store write](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift)

Keep the existing restore path. For ordinary setup, use phase 00’s result to decide whether to show the picker. If the wait times out or the read fails, stay in setup and offer Retry. When rows exist, skip both selection and appearance editing. Do not create a replacement list from whatever portion of A’s data happens to be visible.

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

## Refinement trigger and resume point

After phase 00 establishes how to identify an import and read saved rows, refine the skip and empty-list paths in the existing flow. Start with the no-write test. The December 12 decision leaves [editing existing choices](01a-explicit-region-edits.md) and [deselection](02-retain-deselected-regions.md) for later. Leave region settings unchanged on both personal phones until those paths are verified.
