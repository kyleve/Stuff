# 02 — Show which stay moves with a travel day

- Status: executing
- Depends on: None
- Shared context: [Overview](README.md) · [STU-385](https://linear.app/kve/issue/STU-385/show-which-neighboring-stay-moves-with-an-edited-travel-day) · Audit idea 3

## A change can affect two trips

Move New York’s last day forward twice. The duration updates on each step, the airplane beside Travel day nudges forward and the “Also move” switch is on and draws attention to California. The person editing New York can now see that saving would move a second stay. Nothing has saved yet.

This illustrative edit uses the [shared-day fixture](../../Where/WhereUI/Sources/Forecasting/PlannedStaysView.swift) with arrival July 15, 2026. The travel day belongs to both stays. The editor offers a link once there is an eligible change.

| Draft | New York last day | Nights / inclusive days | California arrival | What to emphasize |
| --- | --- | --- | --- | --- |
| Open | Aug 15 | 31 / 32 | Aug 15 | Nothing |
| Two steps later, linked | Aug 17 | 33 / 34 | Aug 17 | California and the Aug 17 travel day |
| Turn off the link | Aug 17 | 33 / 34 | Aug 15 | Show the overlap warning. No California emphasis or nudge. |

## Why the switch alone can mislead

[PlannedStayEditor](../../Where/WhereUI/Sources/Forecasting/PlannedStayEditor.swift) shows a switch when a neighbor **can** move. It stays available when switched off. [PlannedStayEdit](../../Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift) already decides which exact shared boundaries are eligible. A flexible control can even describe a single exact day. Use the actual proposal and the switch together. Guessing from adjacent dates or control labels could suggest a change the save will never make.

## Steps

1. At the editor’s [boundary bindings](../../Where/WhereUI/Sources/Forecasting/PlannedStayBoundarySection.swift), compare the [model](../../Where/WhereUI/Sources/Forecasting/PlannedStayEditorModel.swift) before and after a user date, flexibility or link edit. Read the changed side, direction in calendar days, duration, proposed previous or next stay, switch state and resulting travel day. Arrival can move the previous departure. Last day can move the next arrival. Keep each side independent. Initial load and passive forecast updates produce no cue.
2. Keep the native [picker and stepper](../../Where/WhereUI/Sources/Forecasting/PlannedStayDateRow.swift) immediate. Transition changed numbers in the formatted duration. When an edit moves a neighbor and its switch is on, emphasize that neighbor’s label once for that edit. Use an underline or weight on the intact localized label. In [overlap labels](../../Where/WhereUI/Sources/Forecasting/PlannedStayOverlapLabels.swift), accept an optional editor-only date and direction. Nudge only the matching airplane a few points toward earlier or later in reading order, then settle. Leave unrelated dates, itinerary labels and warning rows stationary.
3. Drive all effects from the same edit. Replace in-flight feedback on repeat taps. Clear it on unlink, loss of the proposal, validation failure, passive replacement, save or dismissal. Preserve native focus, plural forms and one accessible label per control. Static motion uses immediate text and a stationary emphasis. Keep existing validation, stale-save checks and rollback.

## Acceptance and verification

For R-02 and R-08, exercise the table by stepper and picker, then reverse through Aug 15. Change an arrival with a previous neighbor and edit both ends with only one link enabled. Check that only a moving neighbor is emphasized and saving matches the visible proposal. Cancel preserves the original stays. Try an ambiguous neighbor, a flexible range, an invalid range and a failed save. No false link, stale airplane or suppressed warning may remain. Check a long localized region name and rapid input without moving focus.

Use the shared-day preview only for appearance. For Save and Cancel, follow [PlannedStayEditorModelTests](../../Where/WhereUI/Tests/PlannedStayEditorModelTests.swift). Seed the stays in the in-memory store with `report.forecasts.create(stay:)`, refresh and compare the stored dates with the preview after submission. Extend the editor tests with mounted before/after edits and explicit link eligibility. Keep existing domain results unchanged (X-02).

```sh
./test --only WhereUITests/PlannedStayEditorModelTests \
  --only WhereUITests/PlannedStayDateRowTests \
  --only WhereUITests/PlannedStayEditorTests \
  --only WhereCoreTests/PlannedStayEditTests
./test --snapshots --only WhereUISnapshotTests/PlannedStayEditorSnapshotTests --review
```

## Recovery

When displayed and saved effects diverge, remove the transient emphasis, compare the preview passed into Save with the same fixture and correct the cue in the editor. Leave the domain and save logic intact.

## Scope and decisions

[US-02](README.md#user-stories) · [R-02 and R-08](README.md#requirements) · [X-01 through X-04](README.md#not-required-and-explicitly-avoided). Apply the [shared checks](README.md#implementation-checks) alongside the checks above.

The owner selected idea 3 on December 18, 2026. [Q-01](README.md#questions-and-resolutions) covers the planning horizon. The mechanics here are proposed [design decisions](README.md#shared-decisions).

## Progress

- [x] Derive feedback at the edit boundary.
- [x] Connect duration, neighbor and travel-day feedback.
- [x] Record simulator evidence, review and publish.
- [ ] Finish the hands-on acceptance checks below.

## Execution record

December 18, 2026 · implementing on `codex/motion-02-linked-stays` from [the reviewed plan](https://github.com/kyleve/Stuff/commit/9db30b3df920c3ca613d829e1fae09b90a29fd63).

- `./test --only WhereUITests/PlannedStayEditorModelTests --only WhereUITests/PlannedStayDateRowTests --only WhereUITests/PlannedStayEditorTests --only WhereCoreTests/PlannedStayEditTests --only WhereUITests/WhereStylesheetTests --skip-architecture --skip-host-tests` — 38 tests passed on iPhone 17 with iOS 27.2, including linked edits, reversal, relinking, rollback, mounted controls and motion policy.
- `./test --snapshots --only WhereUISnapshotTests/RegionCustomizeViewSnapshotTests --only WhereUISnapshotTests/OnboardingViewSnapshotTests --only WhereUISnapshotTests/RegionSummaryCardSnapshotTests --only WhereUISnapshotTests/RegionWelcomeCardSnapshotTests --only WhereUISnapshotTests/PlannedStayEditorSnapshotTests --review --timings --record never --skip-architecture --skip-host-tests --no-generate` — The shared run passed all 151 images, including the planned stay editor. It preceded the Broadway-only Reduce Motion override.
- `./swiftformat --lint (changed Swift files) and ./sf-symbols --lint` — Passed on the phase 02 changes.

The same edit proposal drives the switch, the exact shared travel day and the saved itinerary. An unlinked, ambiguous or invalid neighbor gets no emphasis. Review extended the static path to the Broadway override. The underline remains while the airplane and duration update immediately.

The simulator covered proposal changes and mounted controls. Matched motion recordings and a VoiceOver walkthrough of the picker and stepper remain to be checked by hand.

Reviewed the changes against `codex/motion-01-region-ink` and published [`221b48039`](https://github.com/kyleve/Stuff/commit/221b48039e0fb5240975151b58b54f55df3d2e92) in [PR #748](https://github.com/kyleve/Stuff/pull/748). The linked issue remains in review.

## Resume point

Use [PR #748](https://github.com/kyleve/Stuff/pull/748) for the remaining hands-on checks above. Record the result here before marking the phase complete.

## Outcome

Moving one end of a planned stay can also move a neighbor. Highlight the affected switch and travel day as the draft changes so the person editing the trip can see what saving will do. Keep an unlinked neighbor still and show the existing overlap warnings.
