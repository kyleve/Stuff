# 05. Save only the changes made to a planned stay

**Status** `outline` · Independent of region setup and journal edits · [US-04 · R-11](README.md#stories-and-requirements) · [STU-359](https://linear.app/kve/issue/STU-359)

Phone B opens a trip due to end March 10. Phone A extends it to March 12. The change reaches B while the editor is still open. Today pressing Save on B can put March 10 back, even if the person simply opened the trip to look at it.

The editor copies the destination, arrival and departure into a draft. It enables Save for any valid draft. The coordinator checks that the trip still exists and then writes **all three** values as a newer revision. The current tests already cover separate trips and a deletion that has reached the editor. [Editor](../../Where/WhereUI/Sources/Forecasting/PlannedStayEditorModel.swift) · [Coordinator](../../Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift) · [Revision ordering](../../Where/WhereCore/Sources/Forecasting/PlannedStayRecord.swift)

## If the other edit has reached this phone

The editor already remembers the original trip in `PlannedStayEditorModel.Mode.edit`. Remember its generation too, so a draft opened before a reset or restore cannot modify replacement history. A visited or planned region can supply a suggestion. Accepting one edits the destination field. [Destination picker](../../Where/WhereUI/Sources/Forecasting/PlanningRegionSelectionModel.swift)

Compare the final draft with the original. In the example, leaving the draft alone or undoing a change should write zero revisions. Changing only the destination should preserve March 12 and apply the new destination on both phones.

Read the current revision in the expected generation before committing. If the requested value is already there, keep its author and treat the edit as saved. If the same field has changed to a third value, ask for review. A deleted trip stays deleted. An old draft loses permission to write on account or generation change. Home and other trips have their own identities.

Run the coordinator’s date checks on the **combined** result. A new arrival from A might be after B’s proposed departure, even though each edit looked valid on its own. Keep the draft available for correction. Reuse existing revision selection, deletion via a nil value and the saved `changedByDeviceID` to attribute a successful change. [Stay record](../../Where/WhereCore/Sources/Forecasting/PlannedStayRecord.swift) · [Forecasting contracts](../../Where/WhereCore/Sources/Forecasting/AGENTS.md)

## If both phones saved offline

Each editor can do the right thing locally and still lose an edit during sync. Today each phone picks a whole trip revision by update time and then revision UUID. If B’s destination revision wins, it can bring the old departure with it.

Replay that example on two stores. If it loses the extension, save enough information about the edited fields to combine independent changes that form a valid trip.

When both phones changed the **same** field, keep the later original edit in UTC and its author (Q-10). The coordinator can advance the time on a whole revision past a previous revision. That timestamp says little about when someone last edited the destination. Preserve the original field time across unrelated changes and retries. For an exact tie, the existing stable UUID order is one candidate.

An invalid combined date range needs a decision before shipping (Q-12). In the offline case both people already left their editors, so there may be nobody present to correct the draft. If these rules change the archive format, keep the external upgrader able to read v12 and earlier supported archives. [Backup format](../../Where/WhereCore/BACKUP_FORMAT.md#version-12-contents)

## How to verify the change

**Through the editor.** Reproduce March 10 and March 12. Count raw revisions after an unchanged Save, then check the effective dates after changing only the destination. Retry after losing the acknowledgement. Also exercise a same-field disagreement, a compatible date change, an invalid combined range and deletion or generation rotation before Save. A failed write should leave the prior trip intact and the draft available.

**Through sync.** Deliver independent offline changes in opposite orders, repeat deliveries and reopen both stores. Both should show every compatible edit. Also deliver an older change after deletion and check the trip stays deleted.

For the same-field case, have A change the destination at 16:00 UTC and B at 16:05 UTC. Deliver B first, replay A twice and reverse the order on the other phone. Both should show B’s destination and author. Change only A’s departure later and check those results again.

Repeat with equal instants and check that both stores agree. Then seed a whole-trip revision dated ahead of both edits so each writer has to advance its revision timestamp. B’s later original destination edit must still win the 16:00/16:05 case.

## When to refine

Begin with the open-editor regression. Use a separate offline replay to decide what needs to survive sync and resolve Q-12 before shipping. [Decision register](README.md#decisions-and-review)

Extend the following suites when implementation is requested. [editor tests](../../Where/WhereUI/Tests/PlannedStayEditorModelTests.swift) · [coordinator tests](../../Where/WhereCore/Tests/PlannedStayCoordinatorTests.swift) · [record tests](../../Where/WhereCore/Tests/PlannedStayRecordTests.swift)
