# 05. Save only the changes made to a planned stay

**Status** `outline` · Independent of region setup and journal edits · [US-04 · R-11](README.md#stories-and-requirements) · [STU-359](https://linear.app/kve/issue/STU-359)

Phone B opens an existing trip due to end March 10. Phone A extends it to March 12. B receives that edit while its editor is still open. Pressing Save on B must write zero revisions if nothing changed. If B changes only the destination, both phones should show the new destination and March 12.

## What changes

Today the editor copies destination, arrival and departure into a draft and enables Save for any valid draft. The coordinator checks that the trip still exists, then writes the complete draft as a newer revision. The current tests cover separate trip identities and a previously observed deletion. [Editor](../../Where/WhereUI/Sources/Forecasting/PlannedStayEditorModel.swift) · [Coordinator](../../Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift) · [Revision ordering](../../Where/WhereCore/Sources/Forecasting/PlannedStayRecord.swift)

```mermaid
flowchart LR
    E["Open a saved trip"] --> D{"Which values did B change?"}
    D -->|None| N["Close without a write"]
    D -->|Some| C["Read the latest trip in the transaction"]
    C -->|Compatible| S["Apply the edits and validate the resulting trip"]
    C -->|Conflicting or deleted| R["Show current state for review"]
```

Capture the trip ID, original values and data generation at open. At Save, derive changes from the baseline and the final draft, so changing a value and undoing it has no effect. Read the current revision in the expected generation. Keep unedited fields, treat an edit already applied as success, and ask for review if a touched value has since changed to a third value. Revalidate the combined arrival/departure windows. If they conflict, preserve the draft for correction. A deleted trip stays deleted, and a draft from a retired account or generation cannot recreate it. Home and other trips keep their own identities.

```swift
// Proposed normal edit entry point. The baseline carries the generation and stay ID.
let changes = draft.changes(from: baseline)
if !changes.isEmpty {
    try await plannedStays.apply(changes, basedOn: baseline)
}
```

Separately exercise A and B editing while disconnected. Today's single winning whole-trip revision can drop an independent edit even when each local Save uses a fresh read. During refinement, evaluate storing the changed fields with enough revision history to combine independent edits after delivery. Specify resolution of competing same-field values, deletion and invalid combined dates before choosing the stored representation. Include older whole-trip records, backup round trips and incompatible writers if the representation changes.

## Acceptance and handoff

- Reproduce the March 10/12 case through the editor. Check the raw revision count for unchanged Save, the effective values after a destination edit, and an identical retry after a lost success response.
- Exercise same-field disagreement, a compatible remote change to another date, a combined window that fails validation, and deletion or generation rotation before Save. A failed write leaves the draft available and the prior trip intact.
- In two stores, deliver disconnected edits in opposite orders and with duplicates, then reopen. Independent valid edits must survive on both phones. A same-field conflict follows the specified policy on each replica. A delayed pre-deletion edit must not revive a deleted trip.

Refine against the current stay model and use the first failing editor regression to choose the smallest change for already-imported edits. Use a separate replay to prove the offline case and resolve Q-10 for same-field conflicts. [Decision register](README.md#decisions-and-review) Extend [editor tests](../../Where/WhereUI/Tests/PlannedStayEditorModelTests.swift), [coordinator tests](../../Where/WhereCore/Tests/PlannedStayCoordinatorTests.swift) and [record tests](../../Where/WhereCore/Tests/PlannedStayRecordTests.swift). Execution awaits a separate request.
