# 01. Open the regular region picker with saved choices during onboarding

**Status** `outline` · **Depends on** [00 · Read the saved regions](00-verify-setup-decision.md) · [STU-356](https://linear.app/kve/issue/STU-356)

Suppose phone A has New York and Ontario selected in a particular order, each with its own color and symbol. Setup on phone B should open the same picker with both selections, their order and their appearance intact. If they like the list as it is, one tap on Continue should be enough. That includes people who have chosen no primary regions. Recording can be on or off. [Story US-01 and requirements R-01–03](README.md#stories-and-requirements)

## Why prefilling alone is insufficient

Suppose B opens the picker with New York selected. While the picker is open, iCloud delivers Ontario and a new symbol for New York from A. The person on B only changes New York’s color. Sending the entire contents of the picker back to the store would remove Ontario and put the old symbol back.

This risk exists in both places that show `RegionPickerView`. Onboarding starts with an empty `PrimaryRegionDraft`, requires a selection and sends the whole list at Finish. Today a failed save is logged and setup still finishes. Settings already compares the draft with its opening values and skips an unchanged save. Once anything changes, however, it also sends the whole list. [Onboarding finish](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift) · [Settings draft](../../Where/WhereUI/Sources/Regions/RegionsSettingsDraft.swift) · [Shared draft](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift)

## Open the same editor from both places

Use the successful read from phase 00 to seed the onboarding draft once. Keep the original order, appearances and membership so that Save can tell what changed. Also remember the account, store and generation that supplied them. A generation identifies the current history and can change during a restore.

Let the person open appearance editing if they want it. They can continue directly without choosing a region or visiting each appearance screen. If the import or read failed, offer Retry before opening the picker. An appearance supplied for display, an unfamiliar ID and a choice hidden by a list limit should all survive an unchanged Continue.

Share the draft comparison with Settings. Keep the local welcome preference in `RegionsSettingsDraft` so it can still be changed if the region read fails and region editing is disabled. [Onboarding inventory](README.md#which-icloud-records-affect-onboarding) · [Settings view](../../Where/WhereUI/Sources/Regions/RegionsSettingsView.swift)

## When does Where save the draft?

In onboarding, Continue carries the draft through the rest of device setup. Where saves it at Finish. While the person decides whether to record or reviews location access, someone on the other phone could edit the list or replace the entire history.

At Finish, check that Where still has access to the same account, store and generation that supplied the draft. Do this even if the person left every choice alone. If access has changed, discard the stale draft and repeat the import and read checks for the current history before letting setup finish.

Have Settings make the same check when the person taps Save. In both places, compare the final draft with the original. Undoing an edit leaves that field untouched. An unchanged draft performs zero region writes.

## What if the other phone edited the same choices?

In the write transaction, verify that the draft still belongs to the active history. For each deliberate edit, compare the original value, requested value and latest stored value.

| What the store contains | What Save does |
| --- | --- |
| The original value | Apply the requested change. |
| The requested value | Treat the edit as already saved. This also makes a retry safe if the first save succeeded but its acknowledgement was lost. |
| A third value for that same field | Show the current value for review. Keep unrelated draft edits so the person can retry. |

In the example, only the color changes on B. Keep Ontario, the symbol from A, the saved order, unfamiliar rows and all other untouched fields. If the write fails, keep the draft and confirmed device consent, offer Retry and leave setup incomplete.

Add the narrower write at the existing store transaction. Today `WhereServices.setPrimaryRegions` supplies the installation ID and keeps the previous author of a supplied, unchanged row. The final store write still deletes omitted rows. Attribute the changed New York row to B and leave Ontario’s author alone. The backup records one author per region, so this case needs no separate authors for color and symbol. [Attributed store boundary](../../Where/WhereCore/Sources/Persistence/WhereStore.swift) · [Concrete store write](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift)

An actual deselection is a separate operation. Phase 02 implements it so both past and future visits still resolve to the removed region. Build the draft and Save after phase 00, and verify that removal behavior before shipping the editable picker to both phones. [02 · Retain deselected regions](02-retain-deselected-regions.md) · [photo onboarding #579](https://github.com/kyleve/Stuff/pull/579)

## How the draft reaches Finish

This proposed flow groups the device steps together and shows only the region writes during ordinary onboarding.

```mermaid
flowchart TD
    A["Read saved choices (00)"] -->|Success| B["Show the prefilled picker"]
    A -->|Unavailable or failed| R["Offer Retry"] --> A
    B -->|Continue with the draft| D["Complete the device steps"]
    D --> F{"At Finish, can Where still use the same account, store and generation?"}
    F -->|No| L["Discard the stale draft"] --> A
    F -->|Yes| E{"Any region edits?"}
    E -->|No| Z["Finish onboarding"]
    E -->|Yes| C["Compare and save only edited fields in one transaction"]
    C -->|Success| Z
    C -->|Conflict| V["Review the changed value and revise the draft"] --> F
    C -->|Write failed| T["Keep the draft and offer Retry"] --> F
```

## Other ways through setup

Use the same store when assembling the normal app services. For the first recorder, compatibility rules sometimes require confirming recording locally before Where can open the store. Keep that step, then resume the read. Permission, device registration and recording confirmation retain their existing owners. Exercise rejoin, recording-only setup, demo and headless launch as well as ordinary setup. [Bootstrap](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) · [Launch contract](../../Where/Guidance/launch.md) · [Compatibility](../../Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift)

Choosing a backup skips the picker. Keep Merge and Replace on that path. If Where asks for location access, the person must be able to review the result and continue before the import starts. [Restore and location flow](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift)

If photo onboarding lands, pass the same deliberate region edits into its transaction alongside approved history and the import receipt. Skipping photos or finishing with a clean region draft contributes zero region writes.

## How to verify the change

### Exercise the picker through both callers

- Start B with two customized choices from A. Finish once with recording on and once with it off. Repeat with an empty selection and an ID outside the picker’s catalog. Check the displayed order and appearance. Verify that Continue makes no region writes. For an unchanged draft, check again after Finish. Compare the raw values and authors afterward.
- Restore six choices into an account where the primary section shows five. Include a “Used This Year” shortcut or photo suggestion. Continue unchanged and check that all six memberships survive in order.
- Replay the Ontario, symbol and color example in two stores. Compare both after delivery. Repeat without editing, then toggle a pick and undo it. Also save only the welcome preference in Settings, including after a failed region read.
- Change the same color differently on A and B. Deliver A’s change before B saves and check the review path. A change still in transit when B saves needs its own two-store replay.
- Leave the import unfinished, deliver a foreign success or throw during the read. Verify Retry. Fail a write separately, then try a lost acknowledgement. Retry should recheck access and preserve confirmed recording consent.
- After Continue and before Finish, switch accounts, replace the store or reset history in separate runs. Repeat with an edited and an unchanged draft. Neither can complete setup against stale data. Verify zero writes from the old draft and a fresh read before the picker reopens.
- For the phase 02 rollout, remove Ontario, rebuild yesterday’s report and deliver a new GPS point there. Check both reports, both primary lists and the result after relaunch.

### Check what else the second phone can change

**Device setup.** Give A a nickname and a recent recording check-in. An eligible A should influence B’s recommendation. Repeat with a stale check-in, removal, rejoin and compatibility lockout. A removed phone drops out of active recommendations. Only the permitted first-recorder confirmation can run before compatibility allows access. B can register and publish its own status. Check that region saves leave A’s profile and unrelated manual days, samples, corrections and their authors intact. [Recommendation](../../Where/WhereCore/Sources/Devices/RecordingOnboardingRecommendation.swift)

**Backup recovery.** Try Merge and Replace with overlapping records. Verify that the skipped picker writes nothing. Exercise both the location review and a restore with recording off. Interrupt B immediately after commit. Resume exactly once from its own receipt. Replace starts a new generation. Verify that a draft from the previous history or a skipped editor cannot write afterward. [Phase 04](04-backup-merge.md)

**Optional photo review.** Give A a conflicting day and a previously approved photo point. Show B the conflicts and preserve anything it did not approve. Exercise an explicit region edit, no edits, Skip and a lost acknowledgement. A clean draft should never raise a region conflict. Retry must recognize B’s receipt and avoid duplicating points or days. Skip writes no photo history. [Photo commit](https://github.com/kyleve/Stuff/pull/579)

Use isolated stores to control delivery order. Then try the first launch on two matching signed Development builds with disposable data. Extend the following suites through their usual entry points. [picker tests](../../Where/WhereUI/Tests/PrimaryRegionSelectionModelTests.swift) · [onboarding tests](../../Where/WhereUI/Tests/OnboardingFlowModelTests.swift) · [launch tests](../../Where/WhereUI/Tests/WhereLaunchTests.swift) · [store tests](../../Where/WhereCore/Tests/PrimaryRegionStoreTests.swift)

## Refinement trigger and resume point

After phase 00 establishes which import to trust, use its actual read result to refine the picker. Start with unchanged Continue, Ontario arriving during an edit and Retry after a failed Finish. The December 2 review confirmed that main already supplies the saved-region read, Settings comparison and record-level authorship.
