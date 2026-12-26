# 06. Delete a manual entry while keeping GPS corrections

**Status** `outline` · **Integration** [03 · Manual-day identity and revisions](03-manual-day-edits.md) · [US-04 · R-12](README.md#stories-and-requirements) · [STU-360](https://linear.app/kve/issue/STU-360)

## Summary

Deleting a manual day can silently reset GPS corrections made on another phone.

1. **Delete only the reviewed manual entry.** Leave corrected GPS points alone.
2. **Ask for confirmation before restoring a day to GPS.** Refresh the preview if the evidence changes.

## What a swipe currently clears

Suppose you corrected two GPS points on phone A and later delete a manual entry for that day on phone B. You still want your corrections to count. If you want to clear the corrections too, you can choose **Restore to GPS** separately. The owner confirmed that distinction in Q-08.

Today a swipe in Logged Days passes a date to the journal. The journal clears the manual entry, finds all GPS samples on that date and writes a newer reset for each one. The raw samples survive, but a correction made on A even after B opened the list can disappear from the report. The day relabel screen uses the same call when the person actually asks to restore GPS. [Logged Days](../../Where/WhereUI/Sources/Manual/LoggedDaysView.swift) · [Entry editor](../../Where/WhereUI/Sources/Manual/ManualDayView.swift) · [Day relabel](../../Where/WhereUI/Sources/Elsewhere/DayRelabelView.swift) · [Journal](../../Where/WhereCore/Sources/Journal/DayJournal.swift)

## What did the person review?

**Deleting a manual entry.** A row in the list represents one saved entry. Keep its identity or observed revision and generation when presenting it. If a new entry arrives for the same date, or someone deletes and recreates the original, ask the person to review the replacement. Apply this rule to swipes, editor deletion and multi-selection.

**Restoring a day to GPS.** Preview the manual entry, how many points are affected and how their attribution would change. Remember every covered sample ID, including points that currently show no correction. A correction written earlier on another phone might still be in transit. Recording a reset for each confirmed sample ensures that an older correction arriving later stays superseded.

Read the evidence again inside the transaction. If it changed, refresh the preview and require confirmation before writing. A successful restore clears the reviewed manual entry and returns each confirmed sample to GPS while preserving the original observation.

## Keep the two actions distinct in the journal

Use `DayJournal` for both commands. Ordinary Delete can call `store.clearManualDay` after validating the selected entries in the guarded transaction. For a multi-delete, check all of them before removing any and reconcile the journal once.

For Restore to GPS, follow the sample-correction review pattern. `SampleAttributionReset.write` already writes a newer reset per sample and identifies the restoring installation as its author. A retry after a lost acknowledgement belongs to the original action. Treating it as a fresh reset could erase a correction made **after** that action succeeded. [Journal](../../Where/WhereCore/Sources/Journal/DayJournal.swift) · [Correction apply](../../Where/WhereCore/Sources/DataResolution/SampleCorrectionCoordinator.swift) · [Reset revisions](../../Where/WhereCore/Sources/DataResolution/SampleAttributionReset.swift)

The existing per-point restore and explicit year or account erase retain their own scope.

## How to verify the change

- **Delete.** Begin with a manual entry and a corrected point. Correct another point on A while B has the list open. Delete on B. Deliver in both orders and compare raw points, prior revision IDs and effective attribution. Repeat through the editor and multi-select. Each path should remove only the selected entries, keep both corrections and write zero sample resets.
- **Review.** Deliver another correction after B opens the restore preview. A stale confirmation should change nothing. Accept the refreshed proposal and relaunch. Check each point’s GPS attribution, original capture device and the author of the reset.
- **Late delivery.** Send an older correction on a covered point and a new point outside the confirmed set. The old correction stays superseded and the new point survives.
- **Retry.** Lose the acknowledgement, make a new correction and retry the original action. Check that the correction survives. Then deliberately confirm a second reset. It can supersede further corrections even on a point with no visible change.
- **Bulk deletion.** Select two entries. Edit or recreate one remotely before B commits. Both should survive until a fresh selection. Repeat after an account switch or generation change with replacement entries on the same dates.

## When to refine

Use the entry identity and deletion evidence from phase 03 to specify the transaction checks. The owner’s decision in Q-08 already settles what the controls do. [Decision register](README.md#decisions-and-review)

Extend the journal, list and reset tests. Keep the existing restore assertions and atomicity checks on the explicit command. [journal tests](../../Where/WhereCore/Tests/DayJournalTests.swift) · [logged-days tests](../../Where/WhereUI/Tests/LoggedDaysModelTests.swift) · [sample-reset tests](../../Where/WhereCore/Tests/SampleAttributionResetTests.swift) · [atomic reset contract](../../Where/WhereCore/Sources/DataResolution/AGENTS.md)
