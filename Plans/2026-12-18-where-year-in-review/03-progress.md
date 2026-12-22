# 03 — Continue on another device

- Status: outline
- Depends on: [01 — Year facts](01-year-facts.md), [02 — Viewer](02-review.md)
- Shared context: [Overview](README.md)

## Intended outcome

On January 1, someone opens the invitation at the top of Locations on their phone. They close the review after reaching New York. After sync, Continue on their tablet takes them to New York, even if a correction has changed the region ranking. If that chapter has disappeared, start at the calendar. Neither device should interrupt an open review when an update arrives. When two devices disagree, Continue uses the furthest chapter reached.

## Review focus

- [Two devices offline](#two-devices-offline) Can an old progress update bring back a card someone already dismissed? Could a December preview consume January's invitation?

## Two devices offline

The owner wants progress and dismissal to follow the person. Saving a single page number would be fragile. A new region can move every later page. Saving the entire review would also conceal corrections on reopening.

| Action | Expected behavior after sync |
| --- | --- |
| Phone closes on New York. Tablet opens Continue. | Rebuild from the tablet's current history and locate the same chapter. |
| Tablet reaches Flights. The phone only reaches New York and syncs last. | Continue opens Flights on both devices. Swapping delivery order gives the same result. |
| The phone reaches Flights, then goes Back to New York while offline. | Continue still opens Flights after sync. |
| Tablet dismisses the card while the phone is offline. Phone advances and reconnects. | Both cards remain hidden. A review already open on the phone stays put. |
| Phone taps Done. Tablet replays from Settings. | Replay works. The invitation stays hidden. |
| Tablet finishes December's preview. January arrives. | Offer the full review from the beginning. |
| The next January arrives while that review is unfinished. | Keep its furthest chapter in Settings and give the Locations slot to the new year. |
| A backup replacement retires the old data during a save. | The old save cannot change the replacement's progress. |

## Known design and assumptions

Keep the settled chapter, finish and dismissal separate from the annual facts. Scope them to the person's active data, review year and preview or final edition. A chapter key can identify a region across rank changes. Zoom, month detail, animation time and rendered history stay ephemeral. A finish or explicit dismissal wins over any late progress for that edition. Reopening an archive must never recreate an invitation.

[WherePreferences](../../Apple/Apps/Where/WhereCore/Sources/Preferences/AGENTS.md) owns local choices. The proposed path is a generation-scoped record in the existing [store](../../Apple/Apps/Where/WhereCore/Sources/Persistence/WhereStore.swift) behind a WhereCore collaborator, following [attributed changes](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift). Keep offline use available. Observe remote changes without writing them back. Bind writes to the captured store opening and check its generation on each write. Do not let a progress save restart the story or trigger a save loop.

[YearReportModel](../../Apple/Apps/Where/WhereUI/Sources/Model/YearReportModel.swift) refreshes expensive projections on data changes. Evaluate saving changed, settled chapters and an explicit exit against that cost. Avoid writes for frames, gestures and repeated identical values. A failed save needs a visible retry and must leave Close usable. Keep an accepted save with its owner across dismissal.

At refinement, trace the selected shape through [SwiftDataStore](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift), reset, year clearing, account changes, schema inspection, test stores and [compatibility](../../Apple/Apps/Where/WhereCore/Sources/Compatibility/DataModelVersion.swift). If persisted as user data, include lossless Merge and Replace, versioned [backup format](../../Apple/Apps/Where/WhereCore/BACKUP_FORMAT.md), [external upgrade](../../Apple/Apps/Where/Tools/upgrade-backup.rb) and verification under the [backup contract](../../Apple/Apps/Where/WhereCore/Sources/Backup/AGENTS.md). Assess model compatibility separately.

## Questions and learning needed

[Q-06](README.md#q-06) settles sync. [Q-07](README.md#q-07) chooses the furthest chapter reached. Back, detail, replay and a late write from an earlier chapter cannot move Continue backward. Reaching the finale counts as progress. Only Done or explicit card dismissal retires the invitation for that year, subject to [January replacement](README.md#q-08).

For the same story, combine progress by taking the furthest settled chapter regardless of arrival order. Proposed handling for corrected stories is to keep the identities of competing furthest chapters and compare them in the rebuilt order. Resume the furthest that still exists. Start at the calendar when none survives. Opening at a later chapter does not imply that newly inserted chapters were seen. Test a reordered region, an omitted highlight and a removed flight chapter.

Check year clearing against generation reset. These choices affect persistence and [04](04-entry-points.md). The viewer in 02 supplies settled chapter identities and their order within the opening.

Evidence of success includes two isolated stores receiving reordered, repeated and delayed events. Verify convergence, offline relaunch, the table above, failed writes, reset, archive round trips and an unchanged visible chapter. Measure refreshes during rapid navigation. Follow [Where testing](../../Apple/Apps/Where/Guidance/testing.md) with simulated imports.

## Refinement trigger

- Trigger: 02 has stable chapter identities and demonstrated exit behavior.
- Evidence needed: A trace of chapter and exit events, actual refresh costs, the current sync and backup contracts, and [protocol assessment](README.md#ordering-and-cancellation).
- Next action: Verify the furthest-chapter rule against the table and changed histories. Select a compatible persistence design, then specify deterministic tests, upgrade checks and recovery before review.

## Requirement references

[US-02, US-03](README.md#user-stories) need [R-02, R-07, R-09](README.md#requirements) for separate editions, stable sessions and synced continuation.

## Not required and explicitly avoided

[X-01, X-02, X-04](README.md#not-required-and-explicitly-avoided) keep review contents out of persisted progress and preserve editing and replay boundaries.

## Decisions and revisions

2026-12-18 — The owner selected synced progress and dismissal over installation-local state. A follow-up answer selected the furthest reached chapter over the most recent position. The storage design and reconciliation across changed histories remain proposals.

## Resume point

After 02, compare real chapter events against the [two-device examples](#two-devices-offline) and specify how to merge the [furthest chapter](README.md#q-07) across changed histories. No implementation or verification has started.
