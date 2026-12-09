# Set up a second phone without losing shared Where data

You already use Where on phone A. New York and Ontario are on your primary list. You install Where on phone B and sign in to the same iCloud account. When setup asks which regions you want, you expect to see both choices. If you like them, you should be able to tap Continue and move on to recording permissions for this phone.

Today the picker starts empty and the ordinary setup flow requires a selection. Suppose you pick just New York. By the time you finish, iCloud may already have copied Ontario onto B. Where treats your selection as the complete list and deletes Ontario. That deletion can then travel back to A.

Two changes work together here. First, wait for an import into the right database and open the regular picker with the saved choices. Second, save only what the person changed. Even a correctly prefilled picker can be out of date a moment later.

The [delivery order](#backlog-and-delivery-order) explains which checks to run before using each feature on two phones. The [record inventory](#which-icloud-records-affect-onboarding) walks through the rest of setup. Two [open decisions](#two-decisions-still-need-examples) affect later editing work.

## First launch on the second phone

Once Where knows which account to use and has checked that this build can open its data, it can wait for an import. iOS schedules that work. If an import into this store has already succeeded during setup, both the region picker and recording-device discovery can use that observation. Each still reads the data it needs. A local-only store can read immediately. [Apple TN3163](https://developer.apple.com/documentation/technotes/tn3163-understanding-the-synchronization-of-nspersistentcloudkitcontainer) · [Apple on sync timing](https://developer.apple.com/documentation/technotes/tn3164-debugging-the-synchronization-of-nspersistentcloudkitcontainer) · [Apple on import events](https://developer.apple.com/forums/thread/763876)

If the wait times out or a read fails, show Retry. If the read **succeeds** and there are no visible selections, show an empty picker and allow Continue. Simply opening it should never save defaults. [Shared picker](../../Where/WhereUI/Sources/Regions/RegionPickerView.swift) · [Draft](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift)

Suppose Ontario arrives after the picker opens. Changing New York’s color should save just that change. If A also changed that color and B already knows about it, let the person review the disagreement. A failed save keeps the draft available. Continuing unchanged writes zero region records.

Deliberately removing Ontario means something else again. The owner wants it out of the primary list while still counting both past and future visits there. That requires keeping enough information to recognize Ontario when Where interprets GPS coordinates.

## Planning checkpoint

The December 9 review checked the plan against [main at `2f30c37f6`](https://github.com/kyleve/Stuff/tree/2f30c37f6e876a62aa9992fb63ba865a43b6d918). Both phones need to understand the European country IDs introduced in account model v6 and backup v12. The archive still records the same authors. [Account version](../../Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) · [Backup format](../../Where/WhereCore/BACKUP_FORMAT.md#version-12-contents)

Only A currently holds personal history. Before syncing an older store, follow the [recovery steps](../2026-11-20-where-device-attribution/01-location-provenance.md#recovery). Save pending GPS fixes before exporting, keep the original and verify an upgraded copy. If the live store needs the upgrade, restore the verified copy with Replace while A is still local.

Phase 00 is ready to investigate which import Where can trust, including what happens after quitting and reopening setup. Phases 01–06 are outlines. Implementation awaits a separate request. [Phase 00](00-verify-setup-decision.md)

## Backlog and delivery order

### Before connecting B to personal history

Verify the first three phases on matching signed Development builds with disposable data.

1. **Which import can setup trust?** Match Apple’s event to the database Where opened. Reopen B while A makes no changes and check that setup can still finish. The picker needs no separate “regions chosen” flag. [00 · Import readiness and persisted choices](00-verify-setup-decision.md)
2. **Which choices did the person edit?** Share the prefilled picker and its save behavior between onboarding and Settings. Verify Retry, late imports and the other setup routes described below. [01 · Prefilled picker and edit-only Save](01-safe-onboarding.md)
3. **What does deselection mean?** Keep the region available to GPS after removing it from the primary list. Verify reports, sync, backup and any required archive upgrade before relying on removal. [02 · Retain explicit deselections](02-retain-deselected-regions.md)

### Before using other editing paths on both phones

The same risk appears whenever a form or archive holds a partial view of the account. These checks apply when using the corresponding feature. If you plan to use Merge during setup, verify it before importing a personal archive.

- Logging Monday from Siri should preserve a note written earlier in the app. Verify ordinary additions, backfill and edits to shared days before relying on them. This can start independently. [03 · Manual days](03-manual-day-edits.md)
- Merging a backup should preserve rows that the archive omitted. The unfamiliar-region fix can start independently. Full verification also needs the region and manual-day rules. [04 · Backup Merge](04-backup-merge.md)
- Changing a destination should preserve a trip extension made on the other phone. This can start independently. [05 · Planned stays](05-planned-stay-edits.md)
- Deleting a logged entry should leave GPS corrections intact. Verify the separate Restore to GPS command and use phase 03 to recognize a replacement entry on the same date. [06 · Logged Days deletion and GPS restore](06-delete-and-restore-gps.md)

The arrows show which earlier work each step needs for full acceptance. The planned-stay fix can land on its own.

```mermaid
flowchart LR
    I["00 · Import and read"] --> P["01 · Prefilled picker"] --> R["02 · Retain deselected regions"]
    R --> B["04 · Backup Merge"]
    M["03 · Manual-day edits"] --> B
    M --> D["06 · Delete entry or restore GPS"]
    S["05 · Planned-stay edits"]
```

### What the backlog tells us

When we reviewed the backlog on December 2, Linear had 182 open Stuff issues, including 11 High and zero Urgent. The fresh-phone overwrite remains High. Deliberately deselecting a region is the separate Medium issue originally filed as P1. The question of which store finished importing also affects recording-device discovery. [STU-356 · Onboarding overwrite](https://linear.app/kve/issue/STU-356) · [STU-189 · Retain deselections](https://linear.app/kve/issue/STU-189) · [STU-183 · Import readiness](https://linear.app/kve/issue/STU-183)

The November 29 audit linked the four additions to [STU-357 · Manual days](https://linear.app/kve/issue/STU-357), [STU-358 · Backup day conflicts](https://linear.app/kve/issue/STU-358), [STU-359 · Planned stays](https://linear.app/kve/issue/STU-359) and [STU-360 · Logged Days deletion](https://linear.app/kve/issue/STU-360). The region-preservation part of Backup Merge also belongs to [STU-349 · Unfamiliar region IDs](https://linear.app/kve/issue/STU-349). The four new issues had no assigned priority at that review.

The attribution stack recorded 3,134 passing iOS unit tests and a synthetic v9-to-v11 conversion through the production reader. That establishes author preservation on the tested paths. We still need to observe real delivery between two phones. [Landed execution evidence](../2026-11-20-where-device-attribution/03-action-attribution.md#execution-evidence)

Run the Ontario example both on signed hardware and in the two-store fuzzer, where we can control exactly when Ontario arrives. Also let the phones make edits **before either has heard from the other**. A transaction that checks current values can protect an edit B already received. The offline case tests what happens when the two saved versions eventually meet. The broader refresh and catalog work has its own issues. [Fuzzer plan](https://github.com/kyleve/Stuff/pull/626) · [STU-188](https://linear.app/kve/issue/STU-188) · [STU-349](https://linear.app/kve/issue/STU-349)

## Which iCloud records affect onboarding

An account with an empty primary list can still contain years of history. This inventory covers all 13 SwiftData record types on main and the separate iCloud record that controls account compatibility. The examples below double as acceptance cases for setting up B. [Schema](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Launch boundaries](../../Where/Guidance/launch.md)

### Which history may this build open?

The account’s model-version record tells the compatibility service whether this build may open the store. If the account is newer, direct the person to update. There is one existing exception for confirming locally that this phone should be the first recorder before opening. [Compatibility protocol](../../Where/Specifications/CompatibilityPublication/README.md)

Within a store, the **generation** identifies the current history. Replace and reset can start a fresh generation. If the account, store or generation changes while B is waiting or editing, invalidate the old result and draft. Verify that no write crosses that boundary.

### Which regions should appear?

Read the active choices B can display, in saved order with their optional appearances. Leave unfamiliar IDs and missing styling intact. Check the actual stored rows and their authors after an unchanged Continue, including when there are zero visible picks. Then run the late Ontario example. [Store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift)

“Used This Year” can offer shortcuts if report totals are already available. Photo review may also suggest regions. The person can begin with the saved picks without waiting for an annual report or scan. Only choosing a suggestion changes membership. [Picker shortcuts](../../Where/WhereUI/Sources/Regions/RegionPickerModel.swift) · [Photo suggestions under review](https://github.com/kyleve/Stuff/blob/1d2a3d5f3ac0a45da2c0cc685af4da523e3880ac/Where/WhereUI/Sources/Onboarding/PhotoStayReviewView.swift)

### Which phone should record?

Device profiles now carry nicknames and hardware identifiers. Main removed the separate nickname-history model. Check-ins and removals tell B which other phones are present and whether they recently reported recording or needing permission. Use that information to suggest a choice. The person setting up B still confirms the name and decides whether to record on that phone. Where can register B’s own profile and publish its own status. [Recording recommendation](../../Where/WhereCore/Sources/Devices/RecordingOnboardingRecommendation.swift) · [Device contracts](../../Where/WhereCore/Sources/Devices/AGENTS.md)

Rename A and give it a recent recording check-in. B should offer its own model-based name and preserve A’s nickname. Repeat with a stale status and a removed A. Check the recommendation in each case. Check that the recommendation alone cannot enable recording on either phone. An explicit rejoin uses the existing local confirmation.

Theme, onboarding progress and region-welcome preferences live on the device. Restoring preferences can bring back a completed-setup flag, but installation identity and recording consent live in a separate file excluded from backup. B may still need recording confirmation. The OS controls location permission. Demo and preview have isolated stores. A launch without a user interface stays idle until configured. [Preferences](../../Where/WhereCore/Sources/Preferences/WherePreferences.swift) · [Launch contract](../../Where/Guidance/launch.md)

The share extension also uses a local compatibility receipt. It ties permission to write to the device and generation that passed compatibility checks. Opening the picker should never issue such a receipt. [Local receipt](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityReceipt.swift) · [Regions Settings draft](../../Where/WhereUI/Sources/Regions/RegionsSettingsDraft.swift)

### Is there a restore to finish?

If B quits after committing a restore, it needs to resume exactly once. Match B’s pending operation with its own import receipt. Seeing a receipt from A alone should have no effect on setup.

An explicit restore skips the picker. Keep the recording choice and any required location review ahead of the import. Try both Merge and Replace. An explicitly chosen import may change the data it describes. After Replace starts a new generation, a draft from before the restore must lose permission to save. [Backup contracts](../../Where/WhereCore/Sources/Backup/AGENTS.md) · [Launch recovery](../../Where/WhereUI/Sources/Launch/WhereLaunchSteps.swift)

### Which records should pass through untouched?

Seed A with location samples, corrections made by a different device and a manual day with a known author. Add evidence and attachment bytes, a dismissed issue, a planned stay and a Home region. The Home choice used in forecasting is independent of the primary list.

After ordinary setup on B, compare IDs, payloads and available authors, including the authors of evidence and assertions, the dismissing device and the devices that recorded and corrected samples. Repeat with an empty picker and with one deliberate region edit. All these records should survive. [Archive families](../../Where/WhereCore/BACKUP_FORMAT.md) · [Where store](../../Where/WhereCore/Sources/Persistence/WhereStore.swift)

**If photo onboarding lands**, include a previously approved photo point and an existing manual day. Compare the proposed history with both, ask about conflicts and check again when committing. Skip adds no history. A confirmed review saves only approved changes with its receipt and preserves a late unrelated edit. [History reader](../../Where/WhereCore/Sources/Devices/LocationHistoryReader.swift) · [Photo commit under review](https://github.com/kyleve/Stuff/blob/1d2a3d5f3ac0a45da2c0cc685af4da523e3880ac/Where/WhereCore/Sources/PhotoHistory/PhotoHistoryCommit.swift)

## Stories and requirements

### US-01 · Join an existing account on a fresh phone

- R-01. Identify the matching import and distinguish an empty read from a failed one.
- R-02. Prefill the regular picker and offer Retry on failure.
- R-03. Save deliberate edits, protect later imports and keep the draft after failure.

[00 · Verify the import](00-verify-setup-decision.md) · [01 · Prefill the picker](01-safe-onboarding.md)

### US-02 · Remove a primary region and keep recognizing visits

- R-04. Recognize past and future visits to retained regions.
- R-05. Apply the same explicit edits through both pickers.
- R-06. Preserve membership history and authors through sync, backup and upgrade.

[01 · Prefill the picker](01-safe-onboarding.md) · [02 · Retain regions](02-retain-deselected-regions.md)

### US-03 · Set up a device on an account that already has history

- R-07. Check compatibility, recording recommendations and recovery against the relevant records. Keep consent local.
- R-08. Preserve unrelated history and verify exactly what explicit restore and photo actions can change.

[Inventory and tests above](#which-icloud-records-affect-onboarding) · [00 · Verify the import](00-verify-setup-decision.md) · [01 · Prefill the picker](01-safe-onboarding.md)

### US-04 · Preserve work from another phone when editing shared history

- R-09. Distinguish adding regions to a manual day from editing or overriding it.
- R-10. Preserve omitted records on Merge. Keep the phone’s version of a conflicting day and flag it in the import summary.
- R-11. Save only edited trip fields. For both R-09 and R-11, Q-10 governs offline edits to the same note or trip field.
- R-12. Preserve corrections when deleting a manual entry. Clear them through Restore to GPS.

[03 · Manual days](03-manual-day-edits.md) · [04 · Backup Merge](04-backup-merge.md) · [05 · Planned stays](05-planned-stay-edits.md) · [06 · Delete and restore GPS](06-delete-and-restore-gps.md)

### Boundaries

- X-01. This series plans the Development rollout.
- X-02. Ordinary saves can change only the intended data in the account and generation Where has permission to use.
- X-03. Recognition covers retained known regions. A coordinate alone cannot reconstruct a primary selection that an older build physically deleted.
- X-04. Keep explicit Backup Replace and whole-account reset. Limit changes to GPS reset behavior to the reviewed actions in phase 06.

## Decisions and review

### Two decisions still need examples

**Q-11 · deferred.** If disconnected phones each override the entire same day differently, which version should appear? A note has its own rule, but a whole-day choice controls the report. Replay both overrides in the fuzzer and agree on the displayed result before phase 03 is ready. [03 · Manual days](03-manual-day-edits.md)

**Q-12 · deferred.** What if an arrival change and a departure change each work alone but make an invalid trip together? The combined result must still be a valid stay. Replay this when refining phase 05 and decide which valid result to show before shipping. [05 · Planned stays](05-planned-stay-edits.md)

### Resolved questions

Q-01 through Q-10 are closed. The owner made the product decisions. Q-04 records what the November backlog review established.

| ID | Decision |
| --- | --- |
| Q-01 | Wait and offer Retry if iCloud is unavailable, a successful import is missing or the read fails. A successful empty read opens the picker. |
| Q-02 | Keep recognizing past and future visits after deselection (02). |
| Q-03 | Only A has Where. Use its history as the starting point and the offline upgrader when the format changes. |
| Q-04 | The backlog identifies deliberate deselection as the historical P1. The fresh-install overwrite is High. [Migration receipt](../../Tools/BacklogMigration/manifest.json) |
| Q-05 | Showing the regular prefilled picker supersedes the earlier suggestion to skip it using a “regions chosen” bit. |
| Q-06 | Include the other shared records and device-local decisions in US-03. |
| Q-07 | On November 29 the owner added the four editing paths in 03–06. Each has its own rollout check. |
| Q-08 | On November 29 the owner chose to preserve corrections on manual deletion. [06 · Logged Days deletion and GPS restore](06-delete-and-restore-gps.md) |
| Q-09 | On November 29 the owner chose to combine compatible additions on Merge and keep the phone’s version of a conflicting day with a visible warning. [04 · Backup Merge](04-backup-merge.md) |

**Q-10 · offline edits.** On December 2 the owner chose the later original edit time in UTC when two disconnected phones edit the same manual-day note or the same trip field. Preserve the winning author even when the earlier edit arrives last. Choose a stable tie-break during implementation for equal instants. Combine compatible edits to different fields. Backup Merge follows Q-09. [03 · Manual days](03-manual-day-edits.md) · [05 · Planned stays](05-planned-stay-edits.md)

### Review history

On November 29, review matched the inventory to main, the attribution stack and the optional photo branch. Independent review added three cases. Reopen B while A stays idle. Let the person continue without visiting every appearance screen. Exercise picker shortcuts backed by existing history.

A second November review traced manual edits, backups, stays and GPS reset. It added Siri logging over a personal note, merging an old backup after removal and distinguishing a retried reset from a second deliberate reset.

On December 2, review against main at `f6c144165` confirmed that launch already opens one store, Settings already skips unchanged writes and the persisted empty read has a test. The updated cases cover a foreign import, a partial selection and independently authored edits. The readability revision keeps the same decisions, dependencies and verification work. The signed trial and runtime regressions remain pending. [Planning guidance](https://github.com/kyleve/Stuff/pull/635) · [GPS provenance](https://github.com/kyleve/Stuff/pull/573) · [Device profiles](https://github.com/kyleve/Stuff/pull/575) · [Action attribution](https://github.com/kyleve/Stuff/pull/577)

On December 9 the owner requested a correction to the [phase 01 diagram](01-safe-onboarding.md#how-the-draft-reaches-finish). A person can switch accounts after leaving the picker. Both edited and unchanged drafts now reach the same access check at Finish.
