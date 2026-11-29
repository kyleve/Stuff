# 06. Bound a Logged Days deletion to the data the person reviewed

**Status** `outline` · **Integration** [03 · Manual-day identity and revisions](03-manual-day-edits.md) · [US-04 · R-12](README.md#stories-and-requirements) · [STU-360](https://linear.app/kve/issue/STU-360)

Today deleting a row in Logged Days passes a date to the journal. The journal clears the manual entry, finds all GPS samples for that date and appends a reset revision for each one. A point correction made on A after B opened the list can therefore disappear from the effective report when B swipes a manual entry. The day relabel screen calls the same API for its deliberate return to GPS. Both actions preserve the original GPS samples. [Logged Days](../../Where/WhereUI/Sources/Manual/LoggedDaysView.swift) · [Entry editor](../../Where/WhereUI/Sources/Manual/ManualDayView.swift) · [Day relabel](../../Where/WhereUI/Sources/Elsewhere/DayRelabelView.swift) · [Journal](../../Where/WhereCore/Sources/Journal/DayJournal.swift)

## Delete and Restore to GPS

| Person’s action | Commit boundary |
| --- | --- |
| Delete one or more entries in Logged Days, or delete from the manual editor | Remove only the selected manual entries. Carry each entry’s identity or observed revision and generation to the transaction. A newly arrived or recreated entry for the same date requires fresh review. Leave all sample corrections in place. |
| Explicitly restore a day to GPS | Preview the manual entry, affected point count and attribution changes. Capture every covered raw sample ID, including points with no visible correction. At commit, re-read that evidence. If it changed, refresh the preview for confirmation. Preserve the raw points and append a reset revision for every confirmed sample. Older corrections delivered later stay superseded on those samples. |

Reuse the correction coordinator’s compare-at-commit pattern. A multi-delete checks all reviewed entries before writing in a single transaction. Retrying a committed action cannot reset new corrections or delete a later edit. Keep the existing per-point restore and the separately requested whole-year/account erase semantics. [Correction apply](../../Where/WhereCore/Sources/DataResolution/SampleCorrectionCoordinator.swift) · [Reset revisions](../../Where/WhereCore/Sources/DataResolution/SampleAttributionReset.swift)

```mermaid
flowchart TD
    D["Delete a logged entry"] --> M["Remove the manual entry and keep its GPS corrections"]
    R["Restore day to GPS"] --> V{"Does the reviewed evidence still match?"}
    V -->|Yes| A["Apply the reviewed day reset"]
    V -->|Changed| P["Refresh the preview and ask again"]
```

```swift
// Proposed journal commands. Each selection or proposal captures its generation.
try await journal.deleteManualEntries(reviewedEntries)
let result = try await journal.applyReviewedGPSReset(proposal)
```

## Acceptance and handoff

- Start with a manual overlay and a corrected GPS point. A corrects a second point while the delete UI is open on B. Delete the manual entry on B. Check raw samples, prior revision IDs and effective GPS attribution after sync in either order. Exercise row deletion, deletion from the editor and bulk deletion. Each removes the selected manual entries, preserves both corrections and emits zero sample-reset revisions.
- Open the explicit reset preview, then deliver another correction before confirmation. The stale confirmation changes nothing. Accept the refreshed proposal, compare the exact affected IDs and verify the result after relaunch. Deliver an older correction on a covered point and a new point outside the confirmed scope. The older correction stays superseded and the new point survives. Retrying after a lost acknowledgement reuses the original action. A second deliberate reset can advance the cutoff even on a point with no visible correction.
- Multi-select two entries, edit or recreate one remotely and deliver it before B commits. Neither entry is partially removed. Retry with a fresh selection. A stale draft from a previous account or generation cannot act on replacements sharing the same dates.

Q-08 settles the deletion behavior. Refine its implementation against the entry identity and deletion evidence from phase 03. [Decision register](README.md#decisions-and-review)

Use [journal tests](../../Where/WhereCore/Tests/DayJournalTests.swift), [logged-days tests](../../Where/WhereUI/Tests/LoggedDaysModelTests.swift) and [sample-reset tests](../../Where/WhereCore/Tests/SampleAttributionResetTests.swift) to distinguish list deletion, editor deletion and explicit GPS restoration. Keep the existing restore tests and the [atomic reset contract](../../Where/WhereCore/Sources/DataResolution/AGENTS.md) on the explicit command.
