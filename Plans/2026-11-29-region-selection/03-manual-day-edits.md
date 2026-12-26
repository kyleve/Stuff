# 03. Save only the intended manual-day changes

**Status** `outline` · Independent of the onboarding phases · [US-04 · R-09](README.md#stories-and-requirements) · [STU-357](https://linear.app/kve/issue/STU-357)

## Summary

Logging a second region for Monday can replace the first region and a handwritten note.

1. **Add regions without disturbing existing notes or overrides, including through Siri and backfill.**
2. **Save only the fields a person edits.** Conflicting offline overrides of the whole day still need a decision.

## When Siri adds a second region

Phone A logs Ontario for Monday and adds a note about the trip. Later someone tells Siri on phone B to log New York for Monday. They should see both regions and still be able to read the original note. Siri’s automatic “Logged with Siri” text describes the new action. It should have no authority to replace a note someone wrote.

Today the journal sends a whole `DayPresence` on each write. The store replaces an ordinary manual entry, including its note and audit. If two rows share a date, a later write keeps the first and deletes the others. There is already a useful precedent for combining regions. When backfilling a day with an explicit override, the store takes the union. The test `manualDayReplacesOnSecondCall` even expects ordinary replacement. Update that expectation when changing Add and keep the tests for GPS aggregation and explicit overrides. [Journal](../../Where/WhereCore/Sources/Journal/DayJournal.swift) · [Store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Existing test](../../Where/WhereCore/Tests/WhereServicesTests.swift)

## What each action means

**Log a day or backfill a range.** Add the requested regions to each existing day. Keep the other regions, any explicit override and the existing note unless the person also edits it. Commit a range together, record one audit for the action and let the journal reconcile once after commit. Apply these rules in Logged Days, backfill and the Log intents. [Manual form](../../Where/WhereUI/Sources/Manual/ManualDayView.swift) · [Intents](../../Where/WhereIntents/Sources/WhereIntentWriter.swift) · [Relabel](../../Where/WhereUI/Sources/Elsewhere/DayRelabelView.swift)

**Edit a saved entry.** Remember which entry and generation the person opened. At Save, compare the draft with the original. Someone can add or remove particular regions, change the note or deliberately clear it. Leaving the note untouched must preserve a newer note from another phone. Skip unchanged and already-applied writes.

**Relabel, delete or restore GPS.** Relabel explicitly determines which regions count for the day. The raw GPS samples survive. Before replacing or clearing anything, check that the entry and revisions still match what the person reviewed. A deletion followed by recreation on the same date gives the person a different entry to review. The separate [delete and GPS plan](06-delete-and-restore-gps.md) covers how an explicit reset clears corrections.

## When does the other edit become visible?

If B has received A’s edit by Save, `DayJournal` can read the current day inside the existing transaction that checks the generation. Apply compatible changes there. If the same field has changed to a third value, show that value for review and keep the draft.

If both phones were offline, neither can see the other’s change during Save. Replay independent additions and edits to different fields on two stores. If delivery or replay loses data, try retaining the individual contributions for that day.

For competing offline edits to the **note**, keep the later original edit in UTC and its author (Q-10). This rule is independent of time zone and delivery order. Choose a stable tie-break for equal instants when refining, such as an edit ID. Competing overrides of the **entire day** still need a product decision before this phase is ready (Q-11). [Decision register](README.md#decisions-and-review)

## What needs to survive in storage?

Each saved manual day has one author in `DayPresence.changedByDeviceID` and at most one audit. The backup keeps those same fields. In the Siri example that leaves no independent place to identify who wrote the note and who added New York. A later region change can also replace the audit without changing the note.

Use that example to find the least extra information required. Preserve known authors and the note’s original edit time through later changes and delivery. Leave an older note’s time unknown if the source provides no evidence. Protect any representation change through compatibility checks and upgrade a copy of the single populated phone’s archive. [Audit model](../../Where/WhereCore/Sources/Journal/ManualEntryAudit.swift) · [Archived authors](../../Where/WhereCore/BACKUP_FORMAT.md#version-11-contents)

## How to verify the change

- Log Ontario and New York through the form, intent and overlapping multi-day backfill. Verify the manual regions and the combined GPS result. Backfill an overridden day and check that it still controls the effective regions. Retry the same action and expect neither another write nor a fresh audit.
- Run Log Day and Log Trip on an empty day and on one with a personal note. Check Siri’s new audit and the source and text of the owner’s note separately. [Intent tests](../../Where/WhereIntents/Tests/WhereIntentWriterTests.swift)
- Open B’s editor, add Ontario on A, deliver it to B and edit only the note. Both changes should survive. Repeat with a removal, clearing the note, a same-field conflict, delete and recreate, reset and account change. Compare the exact fields, authors and raw GPS counts.

### Replay the offline cases

Create competing rows for one day on separate phones. In another run, make independent changes to one established entry. Reverse delivery on the second phone, repeat each delivery, reopen both stores and make a third edit. Compare the effective regions, reports and recorded authors. Include an edit delayed past deletion and a deliberate recreation afterward. [Day aggregation](../../Where/WhereCore/Sources/Days/DayAggregator.swift) · [Fuzzer and replay plan](https://github.com/kyleve/Stuff/pull/626)

For a concrete ordering check, A edits the note at 16:00 UTC and B at 16:05 UTC. Deliver B first and replay A twice. Reverse that order on the other store. Both phones should keep B’s note and author, even if A added a region later. Repeat with equal instants and verify both phones choose the same winner.

## When to refine

This work can start independently. Begin with the ordinary Add regression and the two offline cases. Use their results to choose storage and resolve Q-11 before marking the phase ready. [Decision register](README.md#decisions-and-review)
