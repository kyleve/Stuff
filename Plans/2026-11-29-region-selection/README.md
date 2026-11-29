# Preserve region history and recognize existing choices during setup

Phone A already has New York and Ontario in a chosen order, with custom appearances. When phone B joins, it should skip both region pages and leave those choices alone. If B cannot tell whether there is a saved decision, setup waits and offers **Retry**. Later, if the owner removes Ontario in Settings, Ontario leaves the primary list. Both phones still recognize yesterday’s and tomorrow’s visits there.

## Planning checkpoint

November 29, 2026. The owner requested planning, confirmed the wait-and-retry behavior, chose continued recognition after deselection, proposed a saved decision marker, and confirmed that A is the only existing installation. A can be upgraded using the existing offline backup script. Live backlog and source verification used main [443f03f0b](https://github.com/kyleve/Stuff/commit/443f03f0b833f0c9c4e33fedca8d7d83d35fb88e), plus the implementation at the tip of [attribution stack #574](https://github.com/kyleve/Stuff/pull/577). The plan covers [STU-356](https://linear.app/kve/issue/STU-356) and [STU-189](https://linear.app/kve/issue/STU-189). Execution awaits a separate request. Start with the marker and offline upgrade in [00](00-verify-setup-decision.md). The owner is handling the stack merge.

## Backlog and source findings

| Issue | Verified scope |
| --- | --- |
| [STU-356](https://linear.app/kve/issue/STU-356) · High, equivalent to the old P0 | Fresh onboarding starts an empty draft. Finishing with one selected region can delete another phone’s imported regions by omission and overwrite the remaining region’s appearance. Automatic Recording Off still follows that write path. It exists on main and the reviewed stack tip. [Onboarding flow](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift) · [Draft commit](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift) |
| [STU-189](https://linear.app/kve/issue/STU-189) · Medium, originally P1 | Both untracking a single region and saving a replacement list can delete its row. Recomputing a GPS day uses geometry derived from the tracked rows, so a visit can become Other even though the raw coordinate survives. Manual assertions and explicit GPS corrections have separate rules. [Store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [History projection](../../Where/WhereCore/Sources/Devices/LocationHistoryReader.swift) |
| [STU-183](https://linear.app/kve/issue/STU-183) · Medium | The discovery observer accepts a successful import from any store. Matching the intended store is necessary if discovery relies on its import. Even a matching notification cannot establish that another phone has exported all its changes. [Import observer](../../Where/WhereCore/Sources/Persistence/CloudKitImportReadiness.swift) · [Apple’s synchronization description](https://developer.apple.com/documentation/technotes/tn3163-understanding-the-synchronization-of-nspersistentcloudkitcontainer) |

The priority check covered 354 Stuff issues, including completed and archived items. STU-188 tracks stale downstream output after a picker edit. STU-349 tracks unfamiliar catalog IDs. Preserve unreadable or unfamiliar saved choices in this work. Their wider UI and refresh policies remain with those issues. The separate fuzzer plan can reuse the two-phone regressions. [STU-188](https://linear.app/kve/issue/STU-188) · [STU-349](https://linear.app/kve/issue/STU-349) · [Sync fuzzer](https://github.com/kyleve/Stuff/pull/626)

## Why a second phone can be unsure

On today’s build, a saved primary-region row is positive evidence that a choice was made in that generation. When there are no local rows, Where currently displays California, New York and the EU. The phone shows those same defaults before the first real choice and while the first phone’s data is still in transit. A SwiftData fetch reads the local store. It does not ask the server whether every other phone has published its changes. A read error, timeout, or unrelated import also leaves the decision unknown. [Default-selection test](../../Where/WhereCore/Tests/PrimaryRegionStoreTests.swift) · [Apple TN3163](https://developer.apple.com/documentation/technotes/tn3163-understanding-the-synchronization-of-nspersistentcloudkitcontainer)

**Use a synced “regions chosen” marker.** A completed decision with zero active regions skips the picker. A verified new source can choose. A missing marker on B means wait. Since only A has Where today, its verified export supplies the initial decision once, before B joins. The converter works on an exported archive. Restore is available during onboarding; 00 covers the destination installation and how to preserve the original. If its old archive is ambiguous, the owner can specify the bit during conversion. The normal app requires only the new format. A reset starts a new generation. This preserves the current minimum-selection UI while keeping the data model unambiguous.

| What Where knows | What the person sees | What setup can write |
| --- | --- | --- |
| A current saved choice exists | Skip selection and appearance customization. Continue the remaining device setup. | No region changes, including on Finish, restart or retry. |
| This is a first setup with authority to initialize | Offer the ordinary picker and customization. | Initialize once. Preserve a decision that arrives while the draft is open. |
| iCloud’s answer is pending, unavailable or ambiguous | Show that Where is checking saved regions. On failure or timeout, stay there and offer Retry. | No region changes. Recheck the current account and generation on Retry. |
| The user selected backup restore, or this installation needs only recording confirmation | Preserve the existing restore or recording-only route. | The chosen restore owns its own writes. An onboarding draft contributes none. |

An empty active list gives all three outcomes in this illustrative comparison:

```mermaid
flowchart TD
    L["The local list is empty"] -->|Chosen| S["Skip region setup"]
    L -->|Confirmed first setup| P["Show the picker"]
    L -->|Sync still pending| R["Wait and offer Retry"]
```

## Stories and requirements

| Story | Requirement | Plan |
| --- | --- | --- |
| US-01 · Join an established account or configure a genuinely new one | R-01 distinguish a saved decision from defaults and unknown sync. R-02 skip both region pages when decided and wait with Retry when unknown. R-03 initialize safely once, preserve racing decisions, restore and device-local recording consent. | [00 · Decision marker](00-verify-setup-decision.md), [01 · Onboarding](01-safe-onboarding.md) |
| US-02 · Change the primary list while keeping accurate visits | R-04 keep recognizing previously selected regions for past and future GPS visits. R-05 apply only intended edits in Settings. R-06 preserve the evidence and authorship across sync, backup Merge/Replace and version transitions. | [02 · Retain deselected regions](02-retain-deselected-regions.md) |

**Boundaries.** X-01 covers planning. Product changes, installing on phones and merging stack #574 require their own authorization. X-02 excludes onboarding’s whole-list replacement and any inference of “never chosen” from displayed defaults, timeouts, or a global import notification. X-03 excludes reconstructing already-deleted memberships and tracking the entire catalog. Persisted records and explicit corrections keep their existing meaning.

## Planning horizon and decisions

1. **[00 · Persist and upgrade the decision](00-verify-setup-decision.md)** is ready. Add the marker and backup contract, prove conversion on a synthetic copy, and test it arriving before or after the list. The supported bootstrap begins with A; a fresh second phone never interprets silence as a new account.
2. **[01 · Safe onboarding](01-safe-onboarding.md)** specifies the High-priority flow and its regression tests. Refine it with 00’s actual interfaces and the merged onboarding routes. It can ship independently of the deselection work.
3. **[02 · Retain deselected regions](02-retain-deselected-regions.md)** outlines explicit Settings edits, retained attribution and backup compatibility. Refine against the integrated marker and actual schema versions. If the owner installs both changes together, upgrade the original archive copy directly to the final supported format.

| ID | Status | Decision, source and next action |
| --- | --- | --- |
| Q-01 | closed | On November 29 the owner chose to wait and offer Retry when iCloud cannot establish a choice. Integrated into R-01–03, the routing table, and both setup plans. A compatibility lockout retains its existing recovery. |
| Q-02 | closed | On November 29 the owner chose to keep recognizing future visits after deselection. R-04–06 and plan 02 use all retained, previously selected regions for attribution and the active subset for primary presentation. Selection-time intervals are unnecessary for this behavior. |
| Q-03 | closed | The owner is the only user and only A has Where. Use an explicit A-first bootstrap and the offline upgrader. This resolves the earlier concern about inferring older accounts or electing between two first phones. Integrated into 00’s conversion/initialization contract and 01’s Retry/restore cases. |
| Q-04 | closed | The live issue priority and original migration bucket agree that deselection was P1. The onboarding overwrite is High. Keep their scopes and priorities distinct. [Migration receipt](../../Tools/BacklogMigration/manifest.json) |
| Q-05 | closed | The owner proposed recording that a choice occurred even when zero regions remain. Adopt the marker over a row-count rule in 00–02. |

## Review and delivery

Reviewed against main and the unmerged attribution stack on November 29. The plan covers the owner’s A-first cutover, a chosen-but-empty list, delayed imports, local recording consent, Settings and backup restoration. Independent review clarified the onboarding-only restore route, prevented fallback choices from leaking into a chosen-empty Merge, and added failed-save recovery on A. Plan 00 is ready. Plans 01 and 02 retain their refinement triggers. The Swift interfaces are sketches. No personal archive was accessed. Simulator and signed-device verification await implementation.
