# 01a. Save only deliberate edits to a shared region list

**Status** `outline` · **Follows** [01 · Join without replacing regions](01-safe-onboarding.md) · [US-01 and US-02, R-03 and R-05](README.md#stories-and-requirements) · [STU-356](https://linear.app/kve/issue/STU-356)

## Summary

Saving an entire region picker draft could undo changes received from another phone while the picker was open.

1. **Save only deliberate changes.** A color edit should leave a newly synced symbol and other regions alone.
2. **Discard drafts that belong to a different account, store or history.** Joining without edits still writes no regions.

## Why this can follow the first trial

The first personal trial can leave both phones’ region settings untouched. Before changing those settings, make sure the editor cannot erase an update that arrived while it was open. The December 12 decision moved this work out of phase 01. Setup still skips the picker when it finds existing choices.

## Why prefilling alone is insufficient

Suppose B opens Settings with New York selected. While the picker is open, iCloud delivers Ontario and a new symbol for New York from A. The person on B only changes New York’s color. Sending the entire contents of the picker back to the store would remove Ontario and put the old symbol back.

Today Settings compares the draft with its opening values and skips an unchanged save. Once anything changes, however, it also sends the whole list. [Onboarding finish](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift) · [Settings draft](../../Where/WhereUI/Sources/Regions/RegionsSettingsDraft.swift) · [Shared draft](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift)

## What the editor needs to remember

Seed the regular picker once with the saved choices the person can edit. Keep the original order, appearances and membership so that Save can tell what changed. Also remember the account, store and generation that supplied them. A generation identifies the current history and can change during a restore.

Let the person leave without visiting every appearance screen. If the read failed, offer Retry before enabling edits. An appearance supplied for display, an unfamiliar ID and a choice hidden by a list limit should all survive an unchanged Save.

Share the comparison wherever the picker can edit stored choices. Keep the local welcome preference in `RegionsSettingsDraft` so it can still be changed if the region read fails and region editing is disabled. [Onboarding inventory](README.md#which-icloud-records-affect-onboarding) · [Settings view](../../Where/WhereUI/Sources/Regions/RegionsSettingsView.swift)

## When does Where save the draft?

Someone on the other phone could edit the list or replace the entire history while this editor is open. In Settings, Save commits the draft. A first selection during setup still follows [phase 01](01-safe-onboarding.md#what-if-the-read-succeeds-but-returns-no-rows). If rows arrive before Finish, discard that draft and read again.

At Save in Settings, check that Where still has access to the same account, store and generation that supplied the draft. Do this even if the person left every choice alone. If access has changed, discard the stale draft and read the current history again.

Compare the final draft with the original. Undoing an edit leaves that field untouched. An unchanged draft performs zero region writes.

## What if the other phone edited the same choices?

In the write transaction, verify that the draft still belongs to the active history. For each deliberate edit, compare the original value, requested value and latest stored value.

| What the store contains | What Save does |
| --- | --- |
| The original value | Apply the requested change. |
| The requested value | Treat the edit as already saved. This also makes a retry safe if the first save succeeded but its acknowledgement was lost. |
| A third value for that same field | Show the current value for review. Keep unrelated draft edits so the person can retry. |

In the example, only the color changes on B. Keep Ontario, the symbol from A, the saved order, unfamiliar rows and all other untouched fields. If the write fails, keep the draft, offer Retry and leave the editor open.

Add the narrower write at the existing store transaction. Today `WhereServices.setPrimaryRegions` supplies the installation ID and keeps the previous author of a supplied, unchanged row. The final store write still deletes omitted rows. Attribute the changed New York row to B and leave Ontario’s author alone. The backup records one author per region, so this case needs no separate authors for color and symbol. [Attributed store boundary](../../Where/WhereCore/Sources/Persistence/WhereStore.swift) · [Concrete store write](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift)

An actual deselection is a separate operation. Phase 02 implements it so both past and future visits still resolve to the removed region. Verify that behavior before allowing removals on personal history. [02 · Retain deselected regions](02-retain-deselected-regions.md) · [photo onboarding #579](https://github.com/kyleve/Stuff/pull/579)

## How Settings saves a draft

An unchanged draft and an edited draft both pass through the same access check.

```mermaid
flowchart TD
    A["Read choices for editing"] -->|Success| B["Show the regular picker"]
    A -->|Unavailable or failed| R["Offer Retry"] --> A
    B -->|Save| F{"Is access to the same history still valid?"}
    F -->|No| L["Discard the stale draft"] --> A
    F -->|Yes| E{"Any region edits?"}
    E -->|No| Z["Close the editor"]
    E -->|Yes| C["Compare and save only edited fields in one transaction"]
    C -->|Success| Z
    C -->|Conflict| V["Review the changed value and revise the draft"] --> F
    C -->|Write failed| T["Keep the draft and offer Retry"] --> F
```

## How to verify the change

- Open Settings on B with two customized choices from A. Repeat with an empty selection and an ID outside the picker’s catalog. Check the displayed order and appearance. Verify that Save makes no region writes for an unchanged draft. Compare the raw values and authors afterward.
- Restore six choices into an account where the primary section shows five. Include a “Used This Year” shortcut or photo suggestion. Save unchanged and check that all six memberships survive in order.
- Replay the Ontario, symbol and color example in two stores. Compare both after delivery. Repeat without editing, then toggle a pick and undo it. Also save only the welcome preference in Settings, including after a failed region read.
- Change the same color differently on A and B. Deliver A’s change before B saves and check the review path. A change still in transit when B saves needs its own two-store replay.
- Fail the initial read. Verify Retry. Fail a write separately, then try a lost acknowledgement. Retry should recheck access and avoid repeating an edit that already succeeded.
- With the editor open, switch accounts, replace the store or reset history in separate runs. Repeat with an edited and an unchanged draft. Neither can save against stale data. Verify zero writes from the old draft and a fresh read before the picker reopens.
- For the phase 02 rollout, remove Ontario, rebuild yesterday’s report and deliver a new GPS point there. Check both reports, both primary lists and the result after relaunch.

**Optional photo review.** Give A a conflicting day and a previously approved photo point. Show B the conflicts and preserve anything it did not approve. Exercise an explicit region edit, no edits, Skip and a lost acknowledgement. A clean draft should never raise a region conflict. Retry must recognize B’s receipt and avoid duplicating points or days. Skip writes no photo history. [Photo commit](https://github.com/kyleve/Stuff/pull/579)

## Refinement trigger and resume point

When shared region editing is needed, use the first-selection tests from phase 01 to refine the write transaction. Start with the late Ontario example and the Settings comparison. If photo onboarding lands, pass deliberate edits into its transaction alongside approved history and the import receipt. Keep device setup and an unchanged join free of region writes. [Picker tests](../../Where/WhereUI/Tests/PrimaryRegionSelectionModelTests.swift) · [Store tests](../../Where/WhereCore/Tests/PrimaryRegionStoreTests.swift) · [Photo onboarding](https://github.com/kyleve/Stuff/pull/579)
