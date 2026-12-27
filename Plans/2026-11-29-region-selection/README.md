# Set up a second phone without changing saved regions

The [first rollout](../2026-11-29-where-sync-rollout/README.md) starts with one local history on phone A and an empty Development iCloud account. Restore one verified backup on a fresh A and let B join the history A uploads.

Suppose the backup contains New York and Ontario. Previously, a fresh B opened an empty picker and required a selection. If you picked just New York and Ontario arrived before Finish, the save could delete Ontario on both phones. Turning recording off on B still allowed that write.

For this rollout, **skip region setup when B finds saved choices**. B still needs its own recording choice and permissions. Finishing setup must leave A’s list alone, even if another region arrives on B in the meantime.

## Planning checkpoint

The December 12 review of [#627](https://github.com/kyleve/Stuff/pull/627) at `18cd5849a` selected the first two phases. The [import check](00-verify-setup-decision.md#progress-and-recovery) and [onboarding flow](01-safe-onboarding.md#implementation-and-verification) are implemented and tested on the simulator. The owner will run the signed two-phone rehearsal separately. Until that passes, keep personal history local.

The December 14 stack update connected this plan to the [merged rollout checklist](../2026-11-29-where-sync-rollout/01-two-phone-trial.md). It also accounts for [linked travel days](https://github.com/kyleve/Stuff/pull/717) in [phase 05](05-planned-stay-edits.md). The first two phases still define the scope of setup.

## Backlog and delivery order

### Before connecting B to personal history

The [rollout checklist](../2026-11-29-where-sync-rollout/01-two-phone-trial.md) owns the device trial. Before deleting the only installation with history, let pending GPS fixes save, keep the original export outside the app and test a restore from a copy in an isolated local-only store. Reopen it and check the saved history.

Use [onboarding Replace](../2026-11-20-where-device-attribution/01-location-provenance.md#recovery) once on a fresh, local-only A installed from Xcode or with `./Where/install`. Check the restored history and confirm that recording is On with Always location access. That lets A publish the account version. Install the matching [InstallerKit download](../../Where/DISTRIBUTION.md) over A’s existing installation so it keeps the same App Group store. Verify the upload before starting B on the same iCloud account. B never imports the ZIP and can leave recording off.

Rehearse two changes on matching signed builds with disposable data.

1. **Which import can setup trust?** Match the import to B’s open store and read the saved choices. Reopen B while A makes no changes. Failure or timeout should offer Retry. [00 · Import readiness and persisted choices](00-verify-setup-decision.md)
2. **Can B join without writing regions?** Skip the picker and appearance screens when choices exist. Complete device setup and check for zero region writes through Finish. Compare the list and known days on both phones. [01 · Join without replacing regions](01-safe-onboarding.md)

### First launch on the second phone

iOS schedules imports. An event for B’s store can satisfy both region setup and recording-device discovery. Each still reads its own data. One successful import can cover only part of the history, so it cannot prove that everything has arrived. [Apple TN3163](https://developer.apple.com/documentation/technotes/tn3163-understanding-the-synchronization-of-nspersistentcloudkitcontainer) · [Apple on sync timing](https://developer.apple.com/documentation/technotes/tn3164-debugging-the-synchronization-of-nspersistentcloudkitcontainer) · [Apple on import events](https://developer.apple.com/forums/thread/763876)

After a successful read with no saved rows, show the regular empty picker. Allow Continue without making a selection or saving display defaults. If you know A has saved choices and B unexpectedly shows that picker, leave it untouched. Check A’s upload and B’s account, then reopen setup. The app has no separate flag telling it what A should contain. [Picker](../../Where/WhereUI/Sources/Regions/RegionPickerView.swift) · [Draft](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift)

### Before using other editing paths on both phones

Keep the region list unchanged on both phones during the first personal trial. The same risk arises whenever a form or archive holds a partial view of the account. Verify each path before using it on personal history.

- A Settings edit must change only the intended fields. If Ontario arrives while you change New York’s color, both changes should survive. [01a · Explicit region edits](01a-explicit-region-edits.md)
- Removing Ontario from the primary list must preserve recognition of past and future visits. This can wait because B joins without editing the list. [02 · Retain deselected regions](02-retain-deselected-regions.md)
- Logging Monday from Siri should preserve a note written earlier in the app. Verify ordinary additions, backfill and edits to shared days before relying on them. This can start independently. [03 · Manual days](03-manual-day-edits.md)
- Merging a backup should preserve rows that the archive omitted. The unfamiliar-region fix can start independently. Full verification also needs the region and manual-day rules. [04 · Backup Merge](04-backup-merge.md)
- Changing a destination should preserve a trip extension made on the other phone. This can start independently. [05 · Planned stays](05-planned-stay-edits.md)
- Deleting a logged entry should leave GPS corrections intact. Verify the separate Restore to GPS command and use phase 03 to recognize a replacement entry on the same date. [06 · Logged Days deletion and GPS restore](06-delete-and-restore-gps.md)

The arrows show which earlier work each step needs for full acceptance. The planned-stay fix can land on its own.

```mermaid
flowchart LR
    I["00 · Import and read"] --> P["01 · Skip the picker"]
    P --> T["First personal trial"]
    P --> E["01a · Edit shared choices"] --> R["02 · Retain deselected regions"]
    R --> B["04 · Backup Merge"]
    M["03 · Manual-day edits"] --> B
    M --> D["06 · Delete entry or restore GPS"]
    S["05 · Planned-stay edits"]
```

### What the backlog tells us

When we reviewed the backlog on December 2, Linear had 182 open Stuff issues, including 11 High and zero Urgent. The fresh-phone overwrite remains High. Deliberately deselecting a region is the separate Medium issue originally filed as P1. The question of which store finished importing also affects recording-device discovery. [STU-356 · Onboarding overwrite](https://linear.app/kve/issue/STU-356) · [STU-189 · Retain deselections](https://linear.app/kve/issue/STU-189) · [STU-183 · Import readiness](https://linear.app/kve/issue/STU-183)

The November 29 audit linked the four additions to [STU-357 · Manual days](https://linear.app/kve/issue/STU-357), [STU-358 · Backup day conflicts](https://linear.app/kve/issue/STU-358), [STU-359 · Planned stays](https://linear.app/kve/issue/STU-359) and [STU-360 · Logged Days deletion](https://linear.app/kve/issue/STU-360). The region-preservation part of Backup Merge also belongs to [STU-349 · Unfamiliar region IDs](https://linear.app/kve/issue/STU-349). The four new issues had no assigned priority at that review.

The attribution stack recorded 3,134 passing iOS unit tests and a synthetic v9-to-v11 conversion through the production reader. That establishes author preservation on the tested paths. We still need to observe real delivery between two phones. [Landed execution evidence](../2026-11-20-where-device-attribution/03-action-attribution.md#execution-evidence)

For later editing, replay the Ontario example in the [two-store fuzzer](https://github.com/kyleve/Stuff/pull/626) when available. Its delivery controls can reproduce edits made before either phone has heard from the other. A transaction that checks current values can protect an edit B already received. The offline case tests what happens when the two saved versions eventually meet. The broader refresh and catalog work has its own issues. [STU-188](https://linear.app/kve/issue/STU-188) · [STU-349](https://linear.app/kve/issue/STU-349)

## Which iCloud records affect onboarding

An account with an empty primary list can still contain years of history. This inventory covers all 13 SwiftData record types on main and the separate iCloud record that controls account compatibility. Use the device and preservation checks for the first trial. Editing, Merge and optional photo cases apply when exercising those paths. [Schema](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Launch boundaries](../../Where/Guidance/launch.md)

### Which history may this build open?

The account’s model-version record tells the compatibility service whether this build may open the store. If the account is newer, direct the person to update. There is one existing exception for confirming locally that this phone should be the first recorder before opening. [Compatibility protocol](../../Where/Specifications/CompatibilityPublication/README.md)

Within a store, the **generation** identifies the current history. Replace and reset can start a fresh generation. If the account, store or generation changes while B is waiting or editing, invalidate the old result and draft. Verify that no write crosses that boundary.

### Which regions should appear?

A single saved choice lets B skip the picker. A row with an unfamiliar ID also counts, even if this build cannot display it. After Finish, compare raw rows, order, optional appearances and authors. Check that Ontario survives even when it arrives late. [Store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift)

When the picker is needed, “Used This Year” can offer shortcuts if report totals are already available. Photo review may also suggest regions. Only choosing a suggestion changes membership. [Picker shortcuts](../../Where/WhereUI/Sources/Regions/RegionPickerModel.swift) · [Photo suggestions under review](https://github.com/kyleve/Stuff/blob/1d2a3d5f3ac0a45da2c0cc685af4da523e3880ac/Where/WhereUI/Sources/Onboarding/PhotoStayReviewView.swift)

### Which phone should record?

Device profiles now carry nicknames and hardware identifiers. Main removed the separate nickname-history model. Check-ins and removals tell B which other phones are present and whether they recently reported recording or needing permission. Use that information to suggest a choice. The person setting up B still confirms the name and decides whether to record on that phone. Where can register B’s own profile and publish its own status. [Recording recommendation](../../Where/WhereCore/Sources/Devices/RecordingOnboardingRecommendation.swift) · [Device contracts](../../Where/WhereCore/Sources/Devices/AGENTS.md)

Rename A and give it a recent recording check-in. B should offer its own model-based name and preserve A’s nickname. Repeat with a stale status and a removed A. Check the recommendation in each case. Check that the recommendation alone cannot enable recording on either phone. An explicit rejoin uses the existing local confirmation.

Theme, onboarding progress and region-welcome preferences live on the device. Restoring preferences can bring back a completed-setup flag, but installation identity and recording consent live in a separate file excluded from backup. B may still need recording confirmation. The OS controls location permission. Demo and preview have isolated stores. A launch without a user interface stays idle until configured. [Preferences](../../Where/WhereCore/Sources/Preferences/WherePreferences.swift) · [Launch contract](../../Where/Guidance/launch.md)

The share extension also uses a local compatibility receipt. It ties permission to write to the device and generation that passed compatibility checks. Reading region choices should never issue such a receipt. [Local receipt](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityReceipt.swift) · [Regions Settings draft](../../Where/WhereUI/Sources/Regions/RegionsSettingsDraft.swift)

### Is there a restore to finish?

If A quits after committing Replace, match its pending operation with its own receipt and resume cleanup without repeating the restore. Seeing A’s receipt on B should have no effect on setup.

An explicit restore skips the picker. Keep the recording choice and any required location review ahead of the import. Use Replace for this rollout. Cover Merge separately in phase 04. An explicitly chosen import may change the data it describes. After Replace starts a new generation, a draft from before the restore must lose permission to save. [Backup contracts](../../Where/WhereCore/Sources/Backup/AGENTS.md) · [Launch recovery](../../Where/WhereUI/Sources/Launch/WhereLaunchSteps.swift)

### Which records should pass through untouched?

Seed A with location samples, corrections made by a different device and a manual day with a known author. Add evidence and attachment bytes, a dismissed issue, a planned stay and a Home region. The Home choice used in forecasting is independent of the primary list.

After ordinary setup on B, compare IDs, payloads and available authors, including the authors of evidence and assertions, the dismissing device and the devices that recorded and corrected samples. Repeat with an empty picker. Cover deliberate edits to an existing list in phase 01a. All these records should survive. [Archive families](../../Where/WhereCore/BACKUP_FORMAT.md) · [Where store](../../Where/WhereCore/Sources/Persistence/WhereStore.swift)

**If photo onboarding lands**, include a previously approved photo point and an existing manual day. Compare the proposed history with both, ask about conflicts and check again when committing. Skip adds no history. A confirmed review saves only approved changes with its receipt and preserves a late unrelated edit. [History reader](../../Where/WhereCore/Sources/Devices/LocationHistoryReader.swift) · [Photo commit under review](https://github.com/kyleve/Stuff/blob/1d2a3d5f3ac0a45da2c0cc685af4da523e3880ac/Where/WhereCore/Sources/PhotoHistory/PhotoHistoryCommit.swift)

## Stories and requirements

### US-01 · Join an existing account on a fresh phone

- R-01. Identify the matching import and distinguish an empty read from a failed one.
- R-02. Skip region setup for saved choices. Show the regular picker after a successful empty read and offer Retry on failure.
- R-03. Join without writing regions. Protect late arrivals when adding the first choices. Phase 01a covers editing an existing list and keeping a failed draft.

[00 · Verify the import](00-verify-setup-decision.md) · [01 · Join without replacing regions](01-safe-onboarding.md)

### US-02 · Remove a primary region and keep recognizing visits

- R-04. Recognize past and future visits to retained regions.
- R-05. Apply only explicit edits in Settings and anywhere the shared picker allows changes.
- R-06. Preserve membership history and authors through sync, backup and upgrade.

[01a · Edit shared choices](01a-explicit-region-edits.md) · [02 · Retain regions](02-retain-deselected-regions.md)

### US-03 · Set up a device on an account that already has history

- R-07. Check compatibility, recording recommendations and recovery against the relevant records. Keep consent local.
- R-08. Preserve unrelated history and verify exactly what explicit restore and photo actions can change.

[Inventory and tests above](#which-icloud-records-affect-onboarding) · [00 · Verify the import](00-verify-setup-decision.md) · [01 · Join without replacing regions](01-safe-onboarding.md)

### US-04 · Preserve work from another phone when editing shared history

- R-09. Distinguish adding regions to a manual day from editing or overriding it.
- R-10. Preserve omitted records on Merge. Keep the phone’s version of a conflicting day and flag it in the import summary.
- R-11. Save only edited trip fields. For both R-09 and R-11, Q-10 governs offline edits to the same note or trip field.
- R-12. Preserve corrections when deleting a manual entry. Clear them through Restore to GPS.

[03 · Manual days](03-manual-day-edits.md) · [04 · Backup Merge](04-backup-merge.md) · [05 · Planned stays](05-planned-stay-edits.md) · [06 · Delete and restore GPS](06-delete-and-restore-gps.md)

### Boundaries

- X-01. This series covers onboarding and shared edits in Development. The first trial needs no new setup mode, synced marker or change to the backup format.
- X-02. Ordinary saves can change only the intended data in the account and generation Where has permission to use.
- X-03. Recognition covers retained known regions. A coordinate alone cannot reconstruct a primary selection that an older build physically deleted.
- X-04. Keep explicit Backup Replace and whole-account reset. Limit changes to GPS reset behavior to the reviewed actions in phase 06.

## Decisions and review

### Two decisions still need examples

#### How should Where reconcile conflicting offline overrides of the same day? What happens when separate arrival and departure edits make a stay invalid?

**Q-11 · deferred.** If disconnected phones each override the entire same day differently, which version should appear? A note has its own rule, but a whole-day choice controls the report. Replay both overrides in the fuzzer and agree on the displayed result before phase 03 is ready. [03 · Manual days](03-manual-day-edits.md)

**Q-12 · deferred.** What if an arrival change and a departure change each work alone but make an invalid trip together? The combined result must still be a valid stay. Replay this when refining phase 05 and decide which valid result to show before shipping. [05 · Planned stays](05-planned-stay-edits.md)

### Resolved questions

#### How should Where use saved region choices during setup and preserve visits after deselection? How should edits, backup merges and deletes preserve that history?

Q-01 through Q-10 are closed. The owner made the product decisions. Q-04 records what the November backlog review established.

| ID | Decision |
| --- | --- |
| Q-01 | Wait and offer Retry if iCloud is unavailable, a successful import is missing or the read fails. A successful empty read opens the picker. |
| Q-02 | Keep recognizing past and future visits after deselection (02). |
| Q-03 | On December 12 the owner confirmed only A has data and it has never synced. Verify its backup before reinstalling, restore once on A and let B join through iCloud. |
| Q-04 | The backlog identifies deliberate deselection as the historical P1. The fresh-install overwrite is High. [Migration receipt](../../Tools/BacklogMigration/manifest.json) |
| Q-05 | The earlier plan always showed the prefilled picker. On December 12 the owner chose to skip it when saved choices exist. Use the normal picker for an empty read. No “regions chosen” flag is needed. |
| Q-06 | Include the other shared records and device-local decisions in US-03. |
| Q-07 | On November 29 the owner added the four editing paths in 03–06. Each has its own rollout check. |
| Q-08 | On November 29 the owner chose to preserve corrections on manual deletion. [06 · Logged Days deletion and GPS restore](06-delete-and-restore-gps.md) |
| Q-09 | On November 29 the owner chose to combine compatible additions on Merge and keep the phone’s version of a conflicting day with a visible warning. [04 · Backup Merge](04-backup-merge.md) |

**Q-10 · offline edits.** On December 2 the owner chose the later original edit time in UTC when two disconnected phones edit the same manual-day note or the same trip field. Preserve the winning author even when the earlier edit arrives last. Choose a stable tie-break during implementation for equal instants. Combine compatible edits to different fields. Backup Merge follows Q-09. [03 · Manual days](03-manual-day-edits.md) · [05 · Planned stays](05-planned-stay-edits.md)

### Review history

On November 29, review matched the inventory to main, the attribution stack and the optional photo branch. Independent review added three cases. Reopen B while A stays idle. Let the person continue without visiting every appearance screen. Exercise picker shortcuts backed by existing history.

A second November review traced manual edits, backups, stays and GPS reset. It added Siri logging over a personal note, merging an old backup after removal and distinguishing a retried reset from a second deliberate reset.

On December 2, review against main at `f6c144165` confirmed that launch already opens one store, Settings already skips unchanged writes and the persisted empty read has a test. The updated cases cover a foreign import, a partial selection and independently authored edits. The readability revision keeps the same decisions, dependencies and verification work. [Planning guidance](https://github.com/kyleve/Stuff/pull/635) · [GPS provenance](https://github.com/kyleve/Stuff/pull/573) · [Device profiles](https://github.com/kyleve/Stuff/pull/575) · [Action attribution](https://github.com/kyleve/Stuff/pull/577)

On December 9 the owner flagged that a person can switch accounts after leaving the picker. The revised [setup flow](01-safe-onboarding.md#where-to-make-the-decision) and [Settings flow](01a-explicit-region-edits.md#how-settings-saves-a-draft) both check access even if the person changed nothing.

The December 9 review checked [account model v6](../../Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) and [backup v12](../../Where/WhereCore/BACKUP_FORMAT.md#version-12-contents) on [main at `2f30c37f6`](https://github.com/kyleve/Stuff/tree/2f30c37f6e876a62aa9992fb63ba865a43b6d918). Use the candidate build’s actual formats when verifying the archive.

On December 12 we separated joining an existing list from editing it. Setup rechecks access at Finish and Settings does so at Save. The persisted read filters unfamiliar IDs, so phase 00 now checks for saved rows before filtering. An independent reader pointed out that Retry is available after a failure, while a successful empty read shows the picker. We clarified when to reopen setup. Technical review also caught that the signed import check needs a CloudKit-enabled build and A needs recording permission for first publication. The simulator tests cover the first two phases. The signed trial still needs to confirm what happens when B reopens while A is idle.
