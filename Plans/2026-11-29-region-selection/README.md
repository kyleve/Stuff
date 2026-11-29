# Preserve shared Where data during onboarding and later edits

On a new phone, open the regular region picker with the choices Where has imported. If New York and Ontario are already saved, show them selected with their saved order and appearance. Continue with no edits writes zero region records. If Ontario arrives while the picker is open and the person changes New York’s color, save only the color. Recording permission and consent still belong to the new phone.

Once both phones are in use, an open editor or an older backup may contain only part of the current history. Four further steps cover adding or editing manual days, merging backups, saving planned stays, and deleting a logged entry or restoring GPS attribution. Each step names what that action can change and gives a regression where the other phone contributed data.

## Planning checkpoint

November 29, 2026. The owner approved the prefilled picker, the onboarding inventory and, following a review of whole-record writes, adding phases 03–06 to this plan. The owner confirmed the Backup Merge and Logged Days deletion rules in Q-08 and Q-09 below. Only phone A has Where today. The owner is handling the attribution stack merge. Execution awaits a separate request. Start the onboarding work with [00 · Import and persisted read](00-verify-setup-decision.md). Manual-day and planned-stay edits have independent starting points below. [Main at review](https://github.com/kyleve/Stuff/tree/443f03f0b833f0c9c4e33fedca8d7d83d35fb88e) · [Attribution stack at review](https://github.com/kyleve/Stuff/tree/f10d81c09c280ce549e64278e2c5e5eabf81796e)

## First launch on the second phone

1. Once the person chooses the real account and compatibility permits access, observe an import for the opened Where store. iOS schedules the import. A successful event describes one batch and can arrive before the picker asks. Reuse that success for other onboarding reads on the same opening. Local-only operation reads immediately. On failure or timeout, offer Retry. [Apple TN3163](https://developer.apple.com/documentation/technotes/tn3163-understanding-the-synchronization-of-nspersistentcloudkitcontainer) · [Apple on sync timing](https://developer.apple.com/documentation/technotes/tn3164-debugging-the-synchronization-of-nspersistentcloudkitcontainer) · [Apple on import events](https://developer.apple.com/forums/thread/763876)
2. Read persisted choices and prefill the existing editor. A successful read of zero visible choices opens an empty picker that can continue unchanged. A read error stays retryable. Rendering the editor never creates default rows. [Shared picker](../../Where/WhereUI/Sources/Regions/RegionPickerView.swift) · [Draft](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift)
3. At Save, apply only intentional membership and field edits to the current data generation. Preserve untouched records and fields. If an edit from A has already reached B and conflicts with the same field in B’s draft, show the current value for review. A failed save retains the draft. Later deselection removes a region from the primary list and keeps past and future visits recognizable.

```mermaid
flowchart TD
    A["Open the real Where store on phone B"] --> B["Wait for its import, then read saved choices"]
    B -->|Failure or timeout| R["Retry"] --> B
    B -->|Read succeeds, even if empty| P["Show the regular region picker"]
    P -->|Accept as shown| N["Continue with zero region writes"]
    P -->|Edit a choice| S["Save only those changes"]
```

## Which iCloud records affect onboarding

The inventory covers all 14 SwiftData record types in the mirrored Where schema and the separate account compatibility record. Read the data each screen consumes. A recent device check-in can change a recommendation while a saved trip can be left entirely alone. Each read and subsequent action belongs to the current account, store opening and data generation. [Schema](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Launch boundaries](../../Where/Guidance/launch.md)

| Existing records | How onboarding uses them | What a second-phone test must establish |
| --- | --- | --- |
| Account model-version control record, then the Where data generation | The compatibility service decides whether this build can open the store. The current data generation identifies which history is live. Only the existing first-recorder eligibility flow can ask for local confirmation before opening. [Compatibility protocol](../../Where/Specifications/CompatibilityPublication/README.md) | A newer account version follows the update route. An account switch or generation change while B is waiting or editing invalidates its result and draft. There are zero stale account writes. |
| Tracked regions, including order, optional appearances and authors | Seed the regular picker with representable, active saved picks. Unfamiliar rows and absent styling stay intact. [Store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) | A clean Continue writes zero region records, including for an empty result. Late Ontario survives an unrelated edit. |
| Recording-device profiles, metadata such as names, status check-ins, and removals | Resolve which devices are still present and whether another recently reported recording or needing permission. Use that to suggest a choice. B explicitly confirms its own consent and may register its profile and publish its own status. [Recording recommendation](../../Where/WhereCore/Sources/Devices/RecordingOnboardingRecommendation.swift) · [Device contracts](../../Where/WhereCore/Sources/Devices/AGENTS.md) | Start with A renamed and recently recording, then repeat with stale status or a removal. B reflects the current recommendation without enabling recording on either phone by implication. An explicit rejoin uses its existing local confirmation route. |
| Backup import receipts in the store and recovery state on this installation | An interrupted restore on B uses B’s pending operation and matching receipt. An explicitly chosen Merge or Replace owns the data changes it describes. Replace rotates the generation. [Backup contracts](../../Where/WhereCore/Sources/Backup/AGENTS.md) · [Launch recovery](../../Where/WhereUI/Sources/Launch/WhereLaunchSteps.swift) | A’s receipt alone cannot complete or resume setup on B. Retry after B’s own committed restore finishes recovery without reimporting. A draft opened before Replace cannot save into the restored history. |
| Location samples, sample-attribution revisions, and manual days | Ordinary onboarding preserves existing observations, corrections and manual entries. If photo-history onboarding lands, its review compares proposed days and previously saved photo points against the existing history and requests a decision on conflicts. It must recheck that evidence at commit. [History reader](../../Where/WhereCore/Sources/Devices/LocationHistoryReader.swift) · [Photo commit under review](https://github.com/kyleve/Stuff/blob/1d2a3d5f3ac0a45da2c0cc685af4da523e3880ac/Where/WhereCore/Sources/PhotoHistory/PhotoHistoryCommit.swift) | Seed a corrected GPS fix, an authoritative manual day and a previously approved photo point. Ordinary Continue preserves their values and authors. In the optional photo flow, Skip adds no history. Explicit review commits only approved changes with its receipt and preserves a late unrelated edit. |
| Evidence records and attachments, dismissed issues, planned stays and Home-region records | These can already describe a populated account with zero primary regions. Ordinary onboarding has no editing step for them. The forecast Home choice and the primary-region list have separate meanings. [Archive families](../../Where/WhereCore/BACKUP_FORMAT.md) · [Where store](../../Where/WhereCore/Sources/Persistence/WhereStore.swift) | Include one of each on A. After B finishes, compare IDs, payloads and available authors, including attachment bytes and the Home choice. Neither an empty picker nor a region edit may erase or recreate them. |

The regular picker can display “Used This Year” shortcuts when report totals are available. Photo review can also suggest regions. Either can help someone find a region. Only an explicit pick changes membership. Show the saved choices without waiting for a full annual report or a photo scan. [Picker shortcuts](../../Where/WhereUI/Sources/Regions/RegionPickerModel.swift) · [Photo suggestions under review](https://github.com/kyleve/Stuff/blob/1d2a3d5f3ac0a45da2c0cc685af4da523e3880ac/Where/WhereUI/Sources/Onboarding/PhotoStayReviewView.swift)

Theme and onboarding progress use Where’s preferences on the device. Installation identity and recording consent use a backup-excluded sidecar, and location permission comes from the OS. Restoring device preferences can bring back an onboarding-complete flag while B still needs recording confirmation. Existing account history alone grants no permission. Demo and preview use isolated stores, and an unconfigured headless launch stays parked. [Preferences](../../Where/WhereCore/Sources/Preferences/WherePreferences.swift) · [Launch contract](../../Where/Guidance/launch.md)

## Stories and requirements

| Story | Acceptance | Plan |
| --- | --- | --- |
| US-01 · Join an existing account on a fresh phone | R-01 observe the admitted store’s import and distinguish a valid empty read from failure. R-02 show the seeded regular editor and offer Retry on failure. R-03 save only deliberate edits, survive later imports and retain the draft after a failed save. | [00](00-verify-setup-decision.md), [01](01-safe-onboarding.md) |
| US-02 · Remove a primary region without losing visit recognition | R-04 recognize past and future visits to retained regions. R-05 use explicit edits in both picker entry points. R-06 preserve the relevant membership history and authorship across sync, backup and upgrade. | [01](01-safe-onboarding.md), [02](02-retain-deselected-regions.md) |
| US-03 · Set up a device on an account that already contains other data | R-07 derive admission, recording advice and recovery from the appropriate records while keeping permission local. R-08 preserve unrelated account records and verify the boundaries of explicit restore and photo actions. | [Inventory and tests above](#which-icloud-records-affect-onboarding), [00](00-verify-setup-decision.md), [01](01-safe-onboarding.md) |
| US-04 · Edit shared history without losing another phone’s work | R-09 distinguish adding manual regions from editing or overriding a day. R-10 preserve omitted records on Merge. For a conflicting manual day, keep the phone’s version and flag the day in the import summary. R-11 save only changed stay fields. R-12 preserve GPS corrections when deleting a manual entry. Clear them through the separate Restore to GPS action. | [03](03-manual-day-edits.md), [04](04-backup-merge.md), [05](05-planned-stay-edits.md), [06](06-delete-and-restore-gps.md) |

**Boundaries.** X-01 covers planning for the Development rollout. X-02 confines normal saving to the intended data in the admitted account and generation. X-03 limits visit recognition to retained known regions. X-04 preserves explicit Backup Replace and whole-account reset, and confines changes to GPS reset behavior to the reviewed actions in 06. A historical membership that was physically deleted cannot be reconstructed reliably from a GPS coordinate.

## Backlog and delivery order

The November 29 backlog check covered 354 Stuff issues, including completed and archived work. Fresh onboarding currently starts with an empty draft and commits it as a replacement list. Fix that High/P0-equivalent issue before connecting B to personal history. The existing Medium/P1 deselection issue covers a separate failure when someone actually removes a region. The store-scoping finding also affects recording-device discovery. [STU-356 · Onboarding overwrite](https://linear.app/kve/issue/STU-356) · [STU-189 · Retain deselections](https://linear.app/kve/issue/STU-189) · [STU-183 · Import readiness](https://linear.app/kve/issue/STU-183)

1. **[00 · Import readiness and persisted choices](00-verify-setup-decision.md)** is ready. Prove an import can be matched to the real store on a supported OS, then share that observation between onboarding reads. The picker requires no decision marker or archive version change.
2. **[01 · Prefilled picker and edit-only Save](01-safe-onboarding.md)** is an outline. Refine against 00’s actual opening and snapshot interfaces. Exercise the other routes in the inventory, including changes that arrive during setup.
3. **[02 · Retain explicit deselections](02-retain-deselected-regions.md)** is an outline. Implement retained membership after the shared editor has an explicit removal operation. Verify past and future recognition before using removal against personal history. If this representation or the attribution stack changes the backup format, keep A’s original export and verify an upgraded copy before installing the incompatible build.
4. **[03 · Manual days](03-manual-day-edits.md)** is an independent outline. Add and backfill should union ordinary manual regions. A note edit should preserve unrelated membership and authorship. Exercise both the app and Siri.
5. **[04 · Backup Merge](04-backup-merge.md)** is an outline. The omitted-region fix can start independently. Complete its retained-membership and overlapping-day tests with 02 and 03. A backup with zero regions must make zero region writes during Merge.
6. **[05 · Planned stays](05-planned-stay-edits.md)** is an independent outline. A clean Save produces no revision. A destination edit preserves the other phone’s new departure date. Also exercise disconnected edits that reach each phone in opposite orders.
7. **[06 · Logged Days deletion and GPS restore](06-delete-and-restore-gps.md)** is an outline. Narrow deletion to the reviewed entry and validate an explicit GPS reset against the corrections it will affect. Integrate the manual-entry identity and delete/recreate rules from 03.

For ordinary setup on phone B, verify 00–02. Verify 04 before using a personal archive with Merge, including during onboarding. Verify 03 and 05 before relying on shared manual or trip edits, and 06 before deleting a logged entry from either phone. The two-store fuzzer can keep each named regression alongside its generated scenarios. A phone receiving a change while a form is open and two phones writing before either receives the other’s change require separate traces.

The arrows show which earlier work each step needs for full acceptance. The planned-stay fix can land on its own.

```mermaid
flowchart LR
    I["00 · Import and read"] --> P["01 · Prefilled picker"] --> R["02 · Retain deselected regions"]
    R --> B["04 · Backup Merge"]
    M["03 · Manual-day edits"] --> B
    M --> D["06 · Delete entry or restore GPS"]
    S["05 · Planned-stay edits"]
```

The November 29 audit linked the four additions to [STU-357 · Manual days](https://linear.app/kve/issue/STU-357), [STU-358 · Backup day conflicts](https://linear.app/kve/issue/STU-358), [STU-359 · Planned stays](https://linear.app/kve/issue/STU-359) and [STU-360 · Logged Days deletion](https://linear.app/kve/issue/STU-360). The region-preservation part of Backup Merge also belongs to [STU-349 · Unfamiliar region IDs](https://linear.app/kve/issue/STU-349). The four new issues have no assigned priority.

For the two-store fuzzer, replay a populated A and a fresh B. Deliver A’s other region while B’s editor is open, then verify B’s explicit edit and the untouched records on both phones. In the fuzzer plan’s earlier rollout example, replace “skip region selection” with “show imported choices and accept them without a region write.” The wider downstream refresh and catalog-compatibility work remains tracked separately. [Fuzzer plan](https://github.com/kyleve/Stuff/pull/626) · [STU-188](https://linear.app/kve/issue/STU-188) · [STU-349](https://linear.app/kve/issue/STU-349)

## Decisions and review

| ID | Status | Decision and source |
| --- | --- | --- |
| Q-01 | closed | The owner chose to wait and offer Retry when iCloud is unavailable. The revised design applies this to a missing successful import or failed read. A successful empty read opens the picker. |
| Q-02 | closed | The owner chose continued recognition of past and future visits after deselection. Phase 02 owns that behavior. |
| Q-03 | closed | Only A has Where. A supplies the starting history. The offline backup tool is available for actual format changes. |
| Q-04 | closed | The backlog and migration receipt identify explicit deselection as the historical P1. Fresh onboarding overwrite is High. [Migration receipt](../../Tools/BacklogMigration/manifest.json) |
| Q-05 | closed | The owner initially suggested a “regions chosen” bit to skip the picker. The later decision to show the regular prefilled picker supersedes both the skip and its marker. |
| Q-06 | closed | The owner requested an audit beyond regions. US-03 covers the other synced record families, device-local choices and route-specific writes in the inventory. |
| Q-07 | closed | On November 29 the owner selected the four additional write paths for this series. Phases 03–06 and their Linear issues cover R-09 through R-12. They have separate rollout checks from onboarding. |
| Q-08 | closed | On November 29 the owner chose to keep GPS corrections when deleting a manual entry. Restore to GPS is a separate action. [06 · Logged Days deletion and GPS restore](06-delete-and-restore-gps.md) |
| Q-09 | closed | On November 29 the owner chose to keep the phone’s version of a conflicting manual day and flag the conflict in the import summary. Compatible additions still merge automatically. [04 · Backup Merge](04-backup-merge.md) |
| Q-10 | deferred | How will disconnected edits to the same field resolve? Replay independent and conflicting edits in both orders during refinement of [03](03-manual-day-edits.md) and [05](05-planned-stay-edits.md). Specify the resolution and its backup representation before those steps become ready. |

Review on November 29 matched the inventory to the schema on main, the attribution stack and the optional photo PR. Independent review added the interrupted-onboarding relaunch with no new cloud writes, Continue without stepping through every appearance, and picker shortcuts backed by existing history. Phase 00 is ready for its initial store-identity proof. The signed-device check must also demonstrate that B can resume when A stays idle. Test the personal rollout first with two matching signed builds and disposable data.

A second source review traced the ordinary manual-day, backup, planned-stay and GPS-reset paths. The new regressions cover Siri logging over a human note, merging an older backup after a removal, and distinguishing a retried GPS reset from a second confirmed reset. Phases 01–06 retain their individual refinement triggers. Runtime reproduction and two-phone verification belong to execution.
