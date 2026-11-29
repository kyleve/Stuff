# 01. Open the regular region picker with saved choices during onboarding

**Status** `outline` · **Depends on** [00 · Read the saved regions](00-verify-setup-decision.md) · [STU-356](https://linear.app/kve/issue/STU-356)

## Intended outcome

Phone A has New York and Ontario in a chosen order, each with a custom appearance. After the initial import and read on B, onboarding shows the regular picker with both regions already selected. The owner can accept them by continuing, or change a selection or appearance and save it. An import or read failure offers Retry. The same rules apply with recording On or Off. [Story US-01 and requirements R-01–03](README.md#stories-and-requirements)

## Open one editor on a successful read

Onboarding and Settings already show `RegionPickerView`. Onboarding constructs an empty `PrimaryRegionDraft` before any fetch. Settings initializes the draft from saved picks, but falls back to an empty editable draft on a read error. Reuse the picker, its appearance controls and its save operation. Let the surrounding flow own navigation and the final button. Use the overview’s inventory when routing device discovery, recovery or photo review. [Which iCloud records affect onboarding](README.md#which-icloud-records-affect-onboarding) · [Onboarding view](../../Where/WhereUI/Sources/Onboarding/OnboardingView.swift) · [Settings editor](../../Where/WhereUI/Sources/Regions/RegionsSettingsView.swift) · [Draft](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift)

- Open the real-account picker after 00 returns a successful read from the admitted store. Seed the draft once with persisted picks in saved order and their appearances. Preserve the baseline and its account, store and generation while the editor is open. A successful empty read presents a clean empty picker. Allow Continue with zero edits, including zero visible picks. A rendered default appearance, an absent region or an ID the picker cannot offer does not establish an edit.
- Let someone accept the displayed choices and continue directly to device setup, including when there are no picks to customize. Today Next requires a selection and sends everyone through per-region appearance pages. Reuse the regular editor’s controls so the owner can open appearance editing deliberately.
- Reuse the admitted store when building the eventual scope. For a first recorder that must confirm this phone’s recording choice before admission, retain that local step and then resume the read. Recording confirmation, permission and device registration keep their existing owners. Preserve the existing restore, rejoin, recording-only, demo and headless routes. An explicit backup restore owns its Merge/Replace writes. [Bootstrap](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) · [Launch contract](../../Where/Guidance/launch.md) · [Compatibility](../../Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift)
- Share one edit contract with Settings. Continuing a clean draft performs zero region writes, including while late data is arriving. If the owner edits, compare each deliberately changed field or membership with its baseline and the current record in one transaction. Persist the edit if the current value still matches the baseline. A value already equal to the requested result needs no write. Preserve unrelated fields, order, unfamiliar IDs, newly arrived rows and existing authors. For example, changing New York’s color preserves its concurrently updated symbol and Ontario’s newly arrived row. If the same field changed to a different value, show the current value and let the owner review it before retrying. On an account or generation change, discard the stale save authority and reload for the current account.
- Use the existing attributed-write contract on builds containing [stack #574](https://github.com/kyleve/Stuff/pull/577). Serialize only confirmed changes. Passing the visible draft to `setPrimaryRegions` would delete omitted records, materialize default styles and renumber filtered picks. Keep unchanged author information intact and attribute an actual edit using the store’s normal rules. [Current store write](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift)
- An explicit deselection uses [02 · Retain deselected regions](02-retain-deselected-regions.md) before the editable picker ships to both phones. The shared draft and Save can be built and tested after 00. Phase 02 supplies the membership write that keeps past and future visits recognizable. If [photo onboarding #579](https://github.com/kyleve/Stuff/pull/579) integrates, carry the same explicit edits into its existing review/receipt transaction. Photo Skip and Finish with a clean region draft contribute zero region writes.

```mermaid
flowchart TD
    A["Read from the admitted store (00)"] -->|Read succeeded| B["Regular picker with saved regions"]
    A -->|Unavailable or failed| R["Offer Retry"] --> A
    B -->|Continue unchanged| F["Continue device setup"]
    B -->|Save edits| C{"Check edited fields against current values"}
    C -->|Compatible| S["Save explicit edits"] --> F
    C -->|Same field changed| V["Review current value"] --> B
    C -->|Account or generation changed| A
```

Proposed caller contract. Plan 00 owns the scoped read. The shared editor retains the original values for touched fields.

```swift
let baseline = try await loadSavedRegionSelection()
let draft = PrimaryRegionDraft(existing: baseline.regions)
// On Save, a clean draft advances with zero region writes.
if !draft.edits.isEmpty {
    try await saveRegionEdits(draft.edits, basedOn: baseline)
}
```

## Evidence for acceptance

| Scenario | Observable result |
| --- | --- |
| B receives A’s two customized picks, then finishes with recording Off. Repeat with recording On, a successful empty read, and a stored ID outside the picker’s catalog. | The shared picker shows representable choices in saved order. A clean Continue completes even with zero visible choices. Inspect the write boundary and verify zero region writes. All raw rows, appearances, order and authors survive. |
| B opens with New York. Ontario arrives while the picker is open, and A changes New York’s symbol. B edits New York’s color. | The save changes only the requested color and attributes the edit to B. Both phones retain Ontario and the symbol after delivery. Repeat with B making zero edits and with B toggling a pick then undoing the toggle. |
| A changes a color and that edit reaches B before B saves a different value for the same field. Separately, the account changes or Reset creates a new generation before Continue. | A conflict visible to B requires review and preserves its draft’s unrelated edits. Recheck admission and generation even on a clean Continue. A stale draft cannot complete the wrong account’s setup. A change still in transit is a separate two-replica convergence case for the fuzzer. |
| A prior Merge left six saved regions. B sees a five-item primary section and a “Used This Year” or photo suggestion. | A clean Continue preserves all six raw memberships and their order. Neither the list limit nor a suggestion adds or removes a region. |
| Import never completes, an unrelated store imports, or fetching regions throws. Separately, saving a valid edit fails. | Retry the read on load failure. Keep the draft on save failure, surface Retry and leave onboarding incomplete. Retry after a successful but unacknowledged save can finish without reapplying it. Preserve confirmed device consent. |
| B removes Ontario, then a historical day is rebuilt and a new GPS fix arrives. Repeat after a relaunch. | Phase 02’s retention tests verify Ontario leaves both primary lists while both visits still resolve to Ontario. Require this result before rollout with the regular picker’s removal action. |
| A’s saved device profile, renamed device and recent recording check-in arrive on B. Repeat with a stale check-in, a removal, rejoin and a compatibility lockout. | Use the existing discovery and eligibility rules. An eligible recent A influences the recommendation. B confirms its own consent. A removed A cannot appear as an active recorder. Only the local recording confirmation allowed by the existing compatibility exception is available before admission. A region save cannot alter A’s device records. [Recommendation](../../Where/WhereCore/Sources/Devices/RecordingOnboardingRecommendation.swift) |
| B selects a backup that overlaps synced records. Exercise Merge and Replace, interrupt immediately after commit, then resume. | [Phase 04](04-backup-merge.md) specifies how Merge handles overlapping records and preserves unrelated destination history. A confirmed Replace uses its own new generation. Recovery recognizes the committed import and resumes exactly once. No picker draft from the former generation, or from the skipped editor, can write afterward. |
| If photo review is integrated, A already has a conflicting manual day and a previously reviewed point. B reviews photos for the same day, with zero region edits. Repeat with an explicit edit, photo Skip and a retry after an interrupted acknowledgement. | Show actual day/point conflicts and preserve unapproved evidence. Commit approved history, explicit region edits and the installation-scoped receipt together. A retry recognizes B’s receipt without duplicating the approved points or days. Photo Skip writes no photo history. A clean region edit never raises a region conflict or rewrites picks, including unrelated late arrivals. [Photo commit](https://github.com/kyleve/Stuff/pull/579) |
| B accepts or edits one region while the store contains unrelated manual days, GPS samples, corrections and other saved account data. | Verify the raw records and authors in those families survive the ordinary picker save. The device profile and check-in may legitimately change when B registers or confirms recording. |

Exercise both normal entry points in [picker tests](../../Where/WhereUI/Tests/PrimaryRegionSelectionModelTests.swift), [onboarding tests](../../Where/WhereUI/Tests/OnboardingFlowModelTests.swift), [launch tests](../../Where/WhereUI/Tests/WhereLaunchTests.swift) and [store tests](../../Where/WhereCore/Tests/PrimaryRegionStoreTests.swift). Use two isolated stores to deliver Ontario while the picker is open. Use two matching signed Development builds on a disposable account to verify the initial-import experience.

## Refinement trigger and resume point

November 29, 2026. The owner chose a picker seeded from the initial read and an ordinary Save. Refine after 00 demonstrates the scoped import wait and persisted read. Use its actual return type, the integrated picker and authorship APIs, and 02’s retained-removal contract. Start with the clean-draft and late-arriving-Ontario tests.
