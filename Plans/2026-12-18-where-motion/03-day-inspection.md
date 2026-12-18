# 03 — Let the inspected date settle on release

- Status: executing
- Depends on: None
- Shared context: [Overview](README.md) · [STU-386](https://linear.app/kve/issue/STU-386/mark-the-date-pinned-when-a-calendar-scrub-ends) · Audit idea 8

## The moment a moving tooltip becomes pinned

Hold on August 14 in the detailed calendar, slide to August 15, then lift between cells. The tooltip stays on the 15th. Let the outline around the 15th contract slightly and settle once. The tooltip stays still. A light haptic tick marks the release even with Reduce Motion, when the outline stays steady too. Pinning here means keeping the tooltip open until the usual dismissal. It creates no bookmark.

Today [CalendarInspection](../../Where/WhereUI/Sources/Primary/CalendarInspection.swift) follows the finger immediately and keeps the last valid day in gaps. A tap, VoiceOver navigation and a successful lift can all end on the same day with no finger position. Animating whenever the date changes would fire throughout the drag and miss a stationary hold.

## Steps

1. In `lift()`, report a successful release only when an active target with a finger point becomes the same visible target without a point. Use the existing [recognizer](../../Where/WhereUI/Sources/Primary/CalendarInspectionLongPress.swift) end path. Cancellation and failure still dismiss. A second end on a pinned day does nothing. Expose a fresh event for each genuine lift on the live inspection, even twice on the same date in separate gestures.
2. Animate only the inset of [CalendarInspectionHighlight](../../Where/WhereUI/Sources/Primary/CalendarDayFrames.swift) by about 1–2 points and return to the normal stroke. Trigger one light impact from the same active release in the [calendar scroll view](../../Where/WhereUI/Sources/Primary/CalendarScrollView.swift). Keep the overview rejection trigger separate. Preserve the tooltip anchor, touch rectangles, underlying cell and focus restoration. Keep the stroke still and distinct in static mode.
3. Drop the effect when tracking restarts, the selection changes, the inspection closes or the calendar loses activity. Keep it local to the live [calendar instance](../../Where/WhereUI/Sources/Primary/CalendarContentView.swift). A flying zoom tile, another pane, a new year or a remeasured frame must never inherit it. No changes to the shared Broadway tooltip or gesture thresholds.

## Acceptance and verification

For R-03 and R-08, assert event counts in the existing state tests and exercise a mounted calendar. Hold without moving, scrub rapidly across a month boundary, pause in a gutter and release. Each successful gesture keeps the last valid day, with one settle and one physical tick. While scrubbing, the outline tracks directly with no lag or per-day feedback.

Cancel before lift, lose the measured day, scroll away, pinch, switch modes and return. No stale pulse or duplicate feedback should fire. Taps and VoiceOver next/previous keep their current focus and dismissal paths. Review the unchanged resting outline and tooltip in both calendar hosts (X-01, X-03).

```sh
./test --only WhereUITests/CalendarInspectionTests \
  --only WhereUITests/CalendarContentViewTests \
  --only WhereUITests/CalendarDayInspectionTests
./test --snapshots --only WhereUISnapshotTests/CalendarInspectionSnapshotTests \
  --only WhereUISnapshotTests/CalendarContentViewSnapshotTests --review
```

## Recovery

If pinning or focus changes, disconnect the release decoration and repeat the gestures on the unchanged inspection state. Restore feedback only after the active-to-pinned transition is unique.

## Scope and decisions

[US-03](README.md#user-stories) · [R-03 and R-08](README.md#requirements) · [X-01 through X-04](README.md#not-required-and-explicitly-avoided). Apply the [shared checks](README.md#implementation-checks) alongside the checks above.

The owner selected idea 8 on December 18, 2026. [Q-01](README.md#questions-and-resolutions) covers the planning horizon. The mechanics here are proposed [design decisions](README.md#shared-decisions).

## Progress

- [x] Expose a successful lift on the live inspection.
- [x] Settle the highlight and fire one tick.
- [x] Record simulator evidence, review and publish.
- [ ] Finish the hands-on acceptance checks below.

## Execution record

December 18, 2026 · implementing on `codex/motion-03-day-inspection` from [the reviewed plan](https://github.com/kyleve/Stuff/commit/9db30b3df920c3ca613d829e1fae09b90a29fd63).

- `./test --only WhereUITests/CalendarInspectionTests --only WhereUITests/CalendarContentViewTests --only WhereUITests/CalendarDayInspectionTests --only WhereUITests/WhereStylesheetTests --skip-architecture --skip-host-tests --no-generate` — 47 of 48 passed on iPhone 17 with iOS 27.2. The new month-boundary test held on to coordinates from before initial scrolling settled.
- `./test --only 'WhereUITests/CalendarContentViewTests/liftInAMonthGapPinsTheLastDayUntilDeactivation(reduceMotion:)' --skip-architecture --skip-host-tests --no-generate` — After measuring again for the second gesture, both motion settings passed. Reviewed the simulator recording of the two runs.
- `./test --snapshots --only WhereUISnapshotTests/CalendarInspectionSnapshotTests --only WhereUISnapshotTests/CalendarContentViewSnapshotTests --review --timings --record never --skip-architecture --skip-host-tests --no-generate` — All 67 images passed. Overview differences remained within comparison tolerances. No references changed.
- `./test --architecture-only` — Architecture checks passed.
- `./swiftformat --lint (changed Swift files) and ./sf-symbols --lint` — Passed on the phase 03 changes.

Only the change from a tracked finger to a pinned date fires the release event. A repeat lift, cancellation, tap or accessibility action cannot replay it. The mounted test remeasures after the initial scroll and exercises a drag through the June–July gap in both motion settings.

The mounted test drives inspection state directly. Confirm recognizer delivery, one light impact per release and VoiceOver focus on a phone.

Reviewed the changes against `codex/motion-02-linked-stays` and published [`7e5f24a9f`](https://github.com/kyleve/Stuff/commit/7e5f24a9f8507e4c74479b8d6174451f1b3a4e21) in [PR #749](https://github.com/kyleve/Stuff/pull/749). The linked issue remains in review.

## Resume point

Use [PR #749](https://github.com/kyleve/Stuff/pull/749) for the remaining hands-on checks above. Record the result here before marking the phase complete.

## Outcome

After a hold and drag, the tooltip stays pinned to the last valid date. Let the day outline settle once and mark the successful release with a single light impact. Taps, VoiceOver navigation, cancelled presses and crossing cells during a drag stay quiet.
