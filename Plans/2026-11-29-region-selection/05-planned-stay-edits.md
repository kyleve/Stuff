# 05. Save only the changes made to a planned stay

**Status** `outline` · Independent of region setup and journal edits · [US-04 · R-11](README.md#stories-and-requirements) · [STU-359](https://linear.app/kve/issue/STU-359)

Phone B opens an existing trip due to end March 10. Phone A extends it to March 12. B receives that edit while its editor is still open. Pressing Save on B must write zero revisions if nothing changed. If B changes only the destination, both phones should show the new destination and March 12.

## What changes

Today the editor copies destination, arrival and departure into a draft and enables Save for any valid draft. The coordinator checks that the trip still exists, then writes the complete draft as a newer revision. The current tests cover separate trip identities and a previously observed deletion. [Editor](../../Where/WhereUI/Sources/Forecasting/PlannedStayEditorModel.swift) · [Coordinator](../../Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift) · [Revision ordering](../../Where/WhereCore/Sources/Forecasting/PlannedStayRecord.swift)

Start with the original trip already held by `PlannedStayEditorModel.Mode.edit` and capture its data generation. Visited and planned destinations supply choices for the editor. Accepting a suggestion changes the destination field. [Destination picker](../../Where/WhereUI/Sources/Forecasting/PlanningRegionSelectionModel.swift)

At Save, derive changes from the baseline and the final draft, so changing a value and undoing it has no effect. Read the current revision in the expected generation. Keep unedited fields, treat an edit already applied as success, and ask for review if a touched value has since changed to a third value. Revalidate the combined arrival/departure windows. If they conflict, preserve the draft for correction. A deleted trip stays deleted, and a draft from a retired account or generation cannot recreate it. Home and other trips keep their own identities.

Reuse the coordinator’s revision choice, date validation, nil deletion and v11 `changedByDeviceID`. A successful edit produces a valid trip attributed to its editor. Selecting a destination that was already current preserves the earlier trip and author. [Stay record](../../Where/WhereCore/Sources/Forecasting/PlannedStayRecord.swift) · [Forecasting contracts](../../Where/WhereCore/Sources/Forecasting/AGENTS.md)

Disconnected edits need their own replay. The current per-trip winner uses update time then revision UUID. That can discard A’s date change when B’s independent destination edit wins. If the two-store trace demonstrates the loss, persist enough information about which fields changed to combine valid independent edits. For competing disconnected edits to the same trip field, Q-10 selects the later original edit instant in UTC. Carry that field’s edit time and author across unrelated later updates and delivery retries. The coordinator can advance the whole-trip revision time past a prior revision, so that value alone cannot identify when an unchanged field was edited. A proposed tie-break for exactly equal instants is the existing stable revision UUID order. Q-12 covers two individually valid date edits that make a combined stay invalid. Resolve it before shipping. Keep the v11 import path through the external upgrader if a wire change is required. [Backup format](../../Where/WhereCore/BACKUP_FORMAT.md#version-11-contents)

## Acceptance and handoff

- Reproduce the March 10/12 case through the editor. Check the raw revision count for unchanged Save, the effective values after a destination edit, and an identical retry after a lost success response.
- Exercise same-field disagreement, a compatible remote change to another date, a combined window that fails validation, and deletion or generation rotation before Save. A failed write leaves the draft available and the prior trip intact.
- In two stores, deliver disconnected edits in opposite orders and with duplicates, then reopen. Independent valid edits must survive on both phones. A changes the destination at 16:00 UTC and B at 16:05 UTC. Deliver B first, replay A twice and reverse delivery on the other phone. Both show B’s destination with its original authorship. Changing only A’s departure later leaves that decision intact. Repeat at equal instants and verify both stores agree. Seed a prior whole-trip revision dated ahead of both edits so each writer has to advance its revision timestamp. The later original destination edit still wins. A delayed pre-deletion edit must not revive a deleted trip.

Refine against the current stay model and use the first failing editor regression to choose the smallest change for already-imported edits. Use a separate replay for the offline case and apply Q-10 for same-field conflicts. [Decision register](README.md#decisions-and-review)

Extend [editor tests](../../Where/WhereUI/Tests/PlannedStayEditorModelTests.swift), [coordinator tests](../../Where/WhereCore/Tests/PlannedStayCoordinatorTests.swift) and [record tests](../../Where/WhereCore/Tests/PlannedStayRecordTests.swift). Execution awaits a separate request.
