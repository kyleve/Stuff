# 02. Keep historical region attribution after deselection

**Status** `outline` · **Follows** [01. Safe onboarding](01-safe-onboarding.md) · **Shared context** [Overview](README.md) · [STU-189](https://linear.app/kve/issue/STU-189)

## Intended outcome

An owner can remove Ontario from their primary regions on phone B. Ontario leaves the active selection on both phones. An existing GPS visit to Ontario still counts when A or B recomputes the report, after reopening Where and after restoring a backup. A new GPS visit on another day also counts as Ontario. Until the owner reselects it, Ontario stays outside the primary list and primary suggestions. Plan 01 protects onboarding independently of storage changes.

| Story | Requirement | Evidence this plan must deliver |
| --- | --- | --- |
| US-02 | R-04 | Verify the same raw GPS sample and effective day before and after deselection. A second fix on a later day counts for Ontario while the region remains inactive. |
| US-02 | R-05 | An intentional Settings edit changes the selected membership or fields. Unseen changes from the other phone survive the save. |
| US-02 | R-06 | Both phones resolve duplicated and reordered imports consistently. Merge, Replace and the offline archive upgrade preserve the membership evidence needed to reproduce the history. |

X-01–X-03 apply. The storage change belongs to an authorized implementation, and onboarding retains its limited initialization command from plan 01. Recovery of previously erased membership and general changes to the region catalog are outside this series.

## Current behavior

`setTrackedRegion(false)` removes matching rows. `setPrimaryRegions` deletes rows absent from the submitted list. `trackedRegions()` and `primaryRegions()` synthesize defaults for an untouched store. The Settings draft filters existing picks to its offered regions and currently falls back to an empty editable draft after a load failure. [SwiftDataStore](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [PrimaryRegionDraft](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift) · [Settings load and save](../../Where/WhereUI/Sources/Regions/RegionsSettingsView.swift)

The report projects raw coordinates through geometry loaded for the current tracked set. The same set also populates active choices and drives live boundary confidence. Deselecting Ontario can therefore change yesterday’s day to Other even though its raw coordinates survive. Existing manual assertions and sample corrections have their own precedence. [LocationHistoryReader](../../Where/WhereCore/Sources/Devices/LocationHistoryReader.swift) · [RegionAttribution](../../Where/WhereCore/Sources/RegionAttribution.swift) · [ReportReader](../../Where/WhereCore/Sources/Reporting/ReportReader.swift)

## Design boundaries

```mermaid
flowchart TD
    S["Settings draft and original selections"] -->|Explicit edits| W["WhereServices and store transaction"]
    W --> H["Generation-scoped membership evidence"]
    H --> A["Active picks with order and appearance"]
    H --> G["Geometry for every retained region"]
    H --> B["Lossless backup and restore"]
    A --> P["Primary lists, suggestions and Elsewhere partition"]
    G --> R["Current fixes, historical reports, maps and intent lookups"]
```

The proposed reads expose the active selection and the region set for attribution in one generation. Each recognized region contributes its geometry independent of the sample time.

```swift
let before = try await services.loadRegionSelectionForEditing()
let edits = draft.changes(from: before)
try await services.applyRegionEdits(edits, basedOn: before)
// Inside readSnapshot for one generation:
let active = try await store.activePrimaryRegions()
let recognized = try await store.regionsForAttribution()
```

- Keep three states distinguishable in the store: no saved decision, saved active picks, and saved evidence with zero active picks. Only the first can synthesize defaults. Preserve the explicit generation-scoped “regions chosen” marker from the setup design through deselection and all backup paths. A chosen marker without any rows is still a decision. Preserve unfamiliar and inactive row identities. B routes on the explicit marker even when rows arrive first. Only the verified source conversion uses rows and owner-declared intent to establish the initial marker. Settings keeps its current requirement for at least one selection. A peer import can still produce an empty active set.
- Deselecting preserves the region ID, last saved appearance, order and original attribution alongside evidence of the removal and its author. Reactivation is an explicit edit. Duplicate physical rows for a region can arrive independently in SwiftData. Define a stable rule for concurrent edits and prove a repeated or stale active row cannot reverse a causally later removal. Apply the same rule to backup Merge.
- Use the baseline captured when the Settings sheet loaded. Submit additions, explicit removals and changed appearance/order. An untouched or unrepresentable row survives. Re-read in the transaction and reject or refresh a touched edit whose baseline changed. Keep the draft and offer a retry after a load/save conflict. A failed load cannot grant replacement authority. [WhereStore](../../Where/WhereCore/Sources/Persistence/WhereStore.swift) · [Generation and snapshot guards](../../Where/WhereCore/AGENTS.md)
- Active membership feeds primary lists, primary suggestions and the primary/Elsewhere partition. Every retained region with known geometry remains available to live GPS matching in the app and App Intents, reports, maps and derived day counts. Existing fix-age, accuracy and boundary-confidence checks still govern a current-region result. Keep all reads contributing to a report in one `readSnapshot`, with the existing removal-cutoff, explicit-correction and manual-day rules. Verify both live and historical outputs independently. [ElsewhereResolver](../../Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift) · [CurrentRegionResolver](../../Where/WhereCore/Sources/Location/CurrentRegionResolver.swift)

## Owner decision and compatibility

On November 29 the owner decided Q-02: “Keep recognizing visits there, but remove it from my primary list.” Use the current generation’s retained region set for fixes captured before, during and after deselection. An offline fix can arrive after a later visit and have the same attribution when replayed. Reactivation changes the active list. Recognition applies to recorded choices available at upgrade and subsequent edits. A legacy physical deletion leaves no evidence of prior membership. Defaults used when no choice was stored remain synthesized. A raw point inside a default region alone cannot establish that it was explicitly chosen. Keep default-only examples separate from the preservation guarantee for saved choices.

The owner confirmed one existing account and access to the offline backup upgrader. Before installing incompatible builds, export the owner’s existing data and retain the original archive. Upgrade a copy with the external tool, validate it through WhereCore’s strict current-format import, and check the result in a disposable store before restoring the owner’s account. Carry the decision established by [plan 00](00-verify-setup-decision.md) in the upgraded archive, including a recorded choice with zero active rows. Preserve the owner’s known decision separately from evidence about individual regions. An archive that omits an old region cannot establish its ID, appearance or selection history. This rollout requires no fleet discovery or in-app legacy conversion. [Offline upgrader](../../Where/Tools/upgrade-backup.rb) · [Backup contracts](../../Where/WhereCore/Sources/Backup/AGENTS.md)

Stack #574 introduces authored choices, a persisted-only read, shared model v5 and backup v11. Some earlier exports recorded synthesized defaults exactly like explicit choices. Preserve the actual exported rows, order, appearance and recorded actors under their source format. Once both phones use the integrated release, the new strict archive must round-trip the generation’s decision, active picks and retained deselections. Advance the shared data version when enabling incompatible semantics so an older installed build cannot delete or reinterpret the rows. Allocate the actual model and archive versions from the implementation base, accounting for plan 00’s marker. [Stack implementation](https://github.com/kyleve/Stuff/pull/577) · [Archive rules at the reviewed stack tip](https://github.com/kyleve/Stuff/blob/eac66013d9e8a538cf777ab73db3941dc5c223a8/Where/WhereCore/BACKUP_FORMAT.md#version-11-contents)

## Evidence required for refinement and delivery

| Scenario | Expected observation |
| --- | --- |
| A selects Ontario and New York, customizes Ontario, and records a GPS point inside it. B removes Ontario, then A relaunches. | Ontario leaves active choices. Both reports retain the historical day and source sample. A fresh confident Ontario fix on another day resolves there through app and intent lookup and adds that day to the report. Primary suggestions exclude Ontario until reactivation. Repeat with a delayed earlier fix and exercise both store mutation paths. |
| B opens Settings. A adds a region or changes a style before B saves. | Unrelated remote fields and raw IDs survive. A same-field conflict yields the documented resolution. Repeated saves and two legal delivery orders yield the same effective result. |
| Compare two physical rows with the same logical region, a late pre-removal row and repeated delivery. | Identical membership evidence produces the same active state on either replica. The removal’s author and the original historical evidence remain attributable. |
| Export after removal. Merge an older archive containing active Ontario, then repeat the Merge. Separately Replace into a new generation. | Merge preserves a known later deselection and existing order/appearance semantics for unrelated choices. Merge retains an established chosen marker, including zero active rows. Replace restores the archived decision, history and active set in its new generation. Late old-generation rows and markers remain invisible. An account reset begins with no persisted choices. |
| Upgrade a synthetic copy of the owner’s known prior archive shape with the offline tool, then load through WhereCore. Try a shared-version reader older than the new writer. | Surviving picks retain their IDs and facts. The conversion creates no evidence for a region already physically deleted. The compatibility gate blocks the incompatible reader. |

Use [TrackedRegionStoreTests](../../Where/WhereCore/Tests/TrackedRegionStoreTests.swift), [PrimaryRegionStoreTests](../../Where/WhereCore/Tests/PrimaryRegionStoreTests.swift), [ReportReaderTests](../../Where/WhereCore/Tests/ReportReaderTests.swift) and [BackupCoordinatorTests](../../Where/WhereCore/Tests/BackupCoordinatorTests.swift) as starting points. Include the Settings commit, widget/intent projections and the offline upgrader under their owning targets. Synthetic in-memory imports can demonstrate ordering and replay. Signed-device propagation remains a separate acceptance check.

## Refinement trigger and resume point

November 29, 2026. The owner identified preserving old data on deselection while planning second-phone onboarding. After plan 01 establishes the read contract, inspect the integrated stack revision and actual fixture results. Select a representation and conflict rule, map the version upgrades and old-reader checks, and promote this outline for review before implementation.
