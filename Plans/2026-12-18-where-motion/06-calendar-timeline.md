# 06 — Carry the same dates between Calendar and Timeline

- Status: executing
- Depends on: [05 — Timeline position](05-timeline-position.md)
- Shared context: [Overview](README.md) · [STU-389](https://linear.app/kve/issue/STU-389/carry-recorded-days-between-calendar-and-timeline) · Audit idea 1

## Follow a month into the ribbon

In Your Year, switch from the compact Calendar overview to Timeline. As the grid fades, one narrow strip of recorded colors forms inside each fully visible, measured month. The strips move to their places along the year ribbon. Switch back and the same marks spread into their months. A gap between trips stays a gap. The picker and destination respond immediately in both directions. Neither view scrolls to center the trip.

Today [YearView](../../Where/WhereUI/Sources/Year/YearView.swift) crossfades mutually exclusive screens. That preserves each view’s navigation but makes the person find the trip again. Keep the crossfade for the surrounding UI. Add a temporary drawing of the data the two views share. It can disappear at any point without changing either screen's state.

## Which marks can move together

This illustrative excerpt enlarges Aug 14–17, 2026 to equal day widths. A and B represent recorded regions in canonical order. Read down each column to follow a date. The arrows indicate correspondence. Only the month strip travels as a unit.

![The strip keeps both recorded regions on Aug 15, leaves Aug 16 blank and drops the plan on Aug 17.](illustrations/august.svg)

The two regions on Aug 15 share day 227. Aug 16 keeps its space. The plan on the 17th stays with the Calendar UI. A year compressed to the occupied dates would erase the gap and put the trip in the wrong place. Derive each column from the report calendar and [ribbon layout](../../Where/WhereUI/Sources/Primary/YearRibbonLayout.swift), including Feb 29. Use recorded day presence, never a screenshot or the [combined inspection facts](../../Where/WhereUI/Sources/Model/CalendarDayInspection.swift).

## When to keep the crossfade

Use spatial motion only for an explicit picker change between a settled overview and a pinned, single-band Timeline of the same loaded year. Require at least one fully visible, measured month with recorded days. Animate only those complete tiles. Let clipped, absent or unmeasured tiles and the other ribbon dates fade normally. Never invent positions beyond the viewport.

Use the ordinary fade for detail Calendar, an ongoing pinch or zoom, a hidden host, missing band, mismatched report, unpinned or separated ribbons, Reduce Motion or unavailable geometry. A snapshot shows the settled mode. A simple fade is also the recovery path if someone switches again before the drawing finishes.

## Steps

1. At the picker binding in YearView, capture outgoing geometry **before** changing the real mode. Keep one stack and picker, the existing mode transition, calendar presentation, sheet ownership and typed scroll roles. Read inherited activity at the host, above the transform that sets child calendar activity to false in Timeline. A mount, restored preference, background refresh or same selection never starts a flight.
2. Resolve [overview tile anchors](../../Where/WhereUI/Sources/Primary/CalendarOverviewMonthButton.swift) and the actual [combined band](../../Where/WhereUI/Sources/Primary/YearRibbonBand.swift) from 05 in YearView coordinates. Account for content translation, viewport clipping and the bottom picker. [Compact cells](../../Where/WhereUI/Sources/Primary/CalendarDayGrid.swift) publish no inspection anchors. Use one strip per measured month anchored to its tile, without adding 365 interactive views or borrowing local scroll coordinates from [calendar zoom](../../Where/WhereUI/Sources/Primary/CalendarZoomFrames.swift). Keep measurement outside layout and scroll targets.
3. Scope a disposable transition to the current switch, year, recorded days, palette, layout and direction. Let the live destination mount immediately. Accept its matching stable geometry during the normal mode crossfade. If that transition finishes first, discard the capture. Ignore late callbacks from earlier switches. Do not wait for forecast positioning, mount a second interactive screen or scroll either side to improve the match.
4. In an inert YearView overlay, render each month's recorded days in calendar order using the [same lane order and tint](../../Where/WhereUI/Sources/Primary/YearRibbonBand.swift). Start the strip inside its month as the grid fades. Compress it into the exact first-through-last-day span on the measured band. Reverse those endpoints on return. Blend the live marks and overlay so a second set of colors never hangs over the landing. Keep labels, projections and the position brackets out of the moving drawing. Start around 400 ms for the whole exchange and tune with matched recordings.
5. Cancel on another request, scroll, active zoom, new data or year, resized viewport, covered tab, sheet, scene exit, static motion or disappearance. Restore normal rendering immediately. The overlay cannot handle touches, expose accessibility elements or update a model. Keep [calendar zoom guards](../../Where/WhereUI/Sources/Primary/CalendarZoomTransitionState.swift) and [Timeline positioning](../../Where/WhereUI/Sources/Primary/PresenceTimelineList.swift) independent.

## Acceptance and verification

For R-06 and R-08, test both mappings for the excerpt, a leap year, partial visibility, a translated viewport, a missing band and a stale callback. In a mounted YearView, switch both ways while idle and rapidly, during zoom, on fold or rotation and while a forecast arrives. Assert the last mode is interactive with one picker and no orphan drawing. Detail keeps its existing saved anchor, overview keeps its own opening position and Timeline restores its own row or initial position (X-02, X-03).

Record an eligible round trip. Pause at departure and landing and compare the same colors, shared day and empty date with the live views at the same scale. Confirm that a normal switch actually travels in both directions. Passing only the fallback cases is insufficient. Exercise each quiet path, VoiceOver order and a dense year on device. Keep the existing switch-during-zoom regression and review resting snapshots.

```sh
./test --only WhereUITests/YearViewTests \
  --only WhereUITests/CalendarContentViewTests \
  --only WhereUITests/CalendarZoomTransitionStateTests \
  --only WhereUITests/CalendarZoomOverlayTests \
  --only WhereUITests/YearRibbonLayoutTests \
  --only WhereUITests/PresenceTimelineListTests
./test --snapshots --only WhereUISnapshotTests/YearViewSnapshotTests \
  --only WhereUISnapshotTests/CalendarContentViewSnapshotTests \
  --only WhereUISnapshotTests/PresenceTimelineListSnapshotTests --review
```

## Recovery

If the drawing misses the ribbon, survives a switch or affects restoration, drop it and keep the normal mode change. Compare both measured endpoints in the same host coordinates before tuning timing. Repeat the eligible round trip and interruption cases before accepting the change.

## Scope and decisions

[US-06](README.md#user-stories) · [R-06 and R-08](README.md#requirements) · [X-01 through X-04](README.md#not-required-and-explicitly-avoided). Apply the [shared checks](README.md#implementation-checks) alongside the checks above.

The owner selected idea 1 on December 18, 2026. [Q-01](README.md#questions-and-resolutions) covers the planning horizon. The mechanics here are proposed [design decisions](README.md#shared-decisions).

## Progress

- [x] Connect the picker and measured bounds.
- [x] Map dates and lanes, draw both directions and handle interruption.
- [x] Record simulator evidence, review and publish.
- [ ] Finish the hands-on acceptance checks below.

## Execution record

December 18, 2026 · implementing on `codex/motion-06-calendar-timeline` from [the reviewed plan](https://github.com/kyleve/Stuff/commit/9db30b3df920c3ca613d829e1fae09b90a29fd63).

- `./test --only WhereUITests/YearViewTests --only WhereUITests/WhereStylesheetTests --skip-architecture --skip-host-tests --no-generate` — All 25 tests passed on iPhone 17 with iOS 27.2. Recorded both directions using the same report and device with standard and reduced motion.
- `./test --only WhereUITests/PrimaryRegionSelectionModelTests --only WhereUITests/RegionSummaryCardTests --only WhereUITests/TiltObservationModifierTests --only WhereUITests/WhereStylesheetTests --only WhereUITests/PlannedStayEditorModelTests --only WhereUITests/PlannedStayDateRowTests --only WhereUITests/PlannedStayEditorTests --only WhereCoreTests/PlannedStayEditTests --only WhereUITests/CalendarInspectionTests --only WhereUITests/CalendarContentViewTests --only WhereUITests/CalendarDayInspectionTests --only WhereUITests/ResolveModelTests --only WhereUITests/ResolutionViewTests --only WhereUITests/YearReportModelTests --only WhereUITests/FlightReviewModelTests --only WhereUITests/YearRibbonLayoutTests --only WhereUITests/PresenceJourneyItemTests --only WhereUITests/PresenceTimelineListTests --only WhereUITests/YearViewTests --only WhereUITests/CalendarZoomTransitionStateTests --only WhereUITests/CalendarZoomOverlayTests --only WhereUITests/WhereFlyoverCatalogTests --only WhereUITests/DataResolutionSettingsViewTests --only WhereUITests/FlightReviewPresentationTests --skip-architecture --skip-host-tests --no-generate --no-build` — All 210 tests in 24 suites across the six steps passed together.
- `./test --snapshots --only WhereUISnapshotTests/YearViewSnapshotTests --only WhereUISnapshotTests/CalendarContentViewSnapshotTests --only WhereUISnapshotTests/PresenceTimelineListSnapshotTests --review --timings --record never --skip-architecture --skip-host-tests --no-generate` — All 127 Calendar, Timeline and Year view images passed with existing references.
- `./test --architecture-only` — No architecture violations.
- `./swiftformat --lint (changed Swift files) and ./sf-symbols --lint` — Passed on the phase 06 changes.

Initially the navigation bar and picker insets were subtracted twice. In the 402-point host that excluded the ribbon at y = 86.7 and the first row of months. The overlay now uses the stack’s measured bounds in the same coordinate space as the tiles. The mounted test checks January 1 in both directions and requires interpolated frames in standard motion only. It uses the same month formatter as the calendar. Review also covered rapid reversal, resize, deferred scroll callbacks and a forecast arriving during travel.

In matched simulator footage the month colors converge on the pinned band and separate again on return. The reduced-motion run crossfades in place. A physical device, VoiceOver focus and frame pacing on a long report still need hands-on review.

Reviewed the changes against `codex/motion-05-timeline-position` and published [`12998c95f`](https://github.com/kyleve/Stuff/commit/12998c95f5200ee16dc58a8f1ef325f25ca3b147) in [PR #753](https://github.com/kyleve/Stuff/pull/753). The linked issue remains in review.

## Resume point

Use [PR #753](https://github.com/kyleve/Stuff/pull/753) for the remaining hands-on checks above. Record the result here before marking the phase complete.

## Outcome

Switching from the calendar overview to Timeline changes where dates appear. Carry each eligible month’s recorded days into their positions on the year ribbon and reverse the movement on return. Preserve gaps, shared days and each view’s scroll behavior.
