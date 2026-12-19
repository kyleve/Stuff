# 06 — Carry the same dates between Calendar and Timeline

- Status: executing
- Depends on: [05 — Timeline position](05-timeline-position.md)
- Shared context: [Overview](README.md) · [STU-389](https://linear.app/kve/issue/STU-389/carry-recorded-days-between-calendar-and-timeline) · Audit idea 1

## Follow a month into the ribbon

In Your Year, tap Show Year in Calendar, then switch to Timeline. Each recorded date starts in its own week and weekday column. The weeks fold together inside each month, then the months gather into the year ribbon. The ribbon springs back to its usual height while the dates stay aligned. Switch back and the same colors unfold into the calendar. A gap between trips stays a gap. The picker and destination respond immediately in both directions. Neither view scrolls to center the trip.

Today [YearView](../../Where/WhereUI/Sources/Year/YearView.swift) crossfades mutually exclusive screens. That preserves each view’s navigation but makes the person find the trip again. Keep the crossfade for the surrounding UI. Add a temporary drawing of the data the two views share. It can disappear at any point without changing either screen's state.

## Which marks can move together

This illustrative excerpt lines up Aug 14–17, 2026 at equal day widths so the date mapping is easy to read. A and B represent recorded regions in canonical order. Read down each column to follow a date. The arrows indicate correspondence. In the app each date starts in its own calendar row, even when the trip spans a weekend.

![The moving dates keep both recorded regions on Aug 15, leave Aug 16 blank and drop the plan on Aug 17.](illustrations/august.svg)

The two regions on Aug 15 share day 227. Aug 16 keeps its space. The plan on the 17th stays with the Calendar UI. A year compressed to the occupied dates would erase the gap and put the trip in the wrong place. Derive each column from the report calendar and [ribbon layout](../../Where/WhereUI/Sources/Primary/YearRibbonLayout.swift), including Feb 29. Use recorded day presence, never a screenshot or the [combined inspection facts](../../Where/WhereUI/Sources/Model/CalendarDayInspection.swift).

## When to keep the crossfade

Use spatial motion only for an explicit picker change between a settled overview and a pinned, single-band Timeline of the same loaded year. Require at least one fully visible, measured month with recorded days. Animate only those complete tiles. Let clipped, absent or unmeasured tiles and the other ribbon dates fade normally. Never invent positions beyond the viewport.

Use the ordinary fade for detail Calendar, an ongoing pinch or zoom, a hidden host, missing band, mismatched report, unpinned or separated ribbons, Reduce Motion or unavailable geometry. A snapshot shows the settled mode. A simple fade is also the recovery path if someone switches again before the drawing finishes.

## Steps

1. At the picker binding in YearView, capture outgoing geometry **before** changing the real mode. Keep one stack and picker, the existing mode transition, calendar presentation, sheet ownership and typed scroll roles. Read inherited activity at the host, above the transform that sets child calendar activity to false in Timeline. A mount, restored preference, background refresh or same selection never starts a flight.
2. Resolve [overview tile anchors](../../Where/WhereUI/Sources/Primary/CalendarOverviewMonthButton.swift) and the actual [combined band](../../Where/WhereUI/Sources/Primary/YearRibbonBand.swift) from 05 in YearView coordinates. Account for content translation, viewport clipping and the bottom picker. Locate the [compact cells](../../Where/WhereUI/Sources/Primary/CalendarDayGrid.swift) from each tile's six fixed weeks, leading blanks, layout direction and grid spacing. Keep inspection anchors and scroll targets unchanged.
3. Scope a disposable transition to the current switch, year, recorded days, palette, layout and direction. Let the live destination mount immediately. Accept its matching stable geometry during the normal mode crossfade. If that transition finishes first, discard the capture. Ignore late callbacks from earlier switches. Do not wait for forecast positioning, mount a second interactive screen or scroll either side to improve the match.
4. In an inert YearView overlay, draw the recorded cells using the [same lane order and tint](../../Where/WhereUI/Sources/Primary/YearRibbonBand.swift). Fold each month into a strip within its own grid, leaving space for every date. Start moving the strips toward the ribbon as the weeks finish folding. Stagger the months slightly and let the band compress and rebound in height once the dates line up. Let the live ribbon regain its color before fading out the drawing. Reverse that path on return. Fade the old forecast before showing the new one. Keep labels, projections and the position brackets out of the moving drawing. Allow 560 ms for the exchange.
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

### Device review

On December 18, 2026, device review of the first build showed the grid disappearing abruptly on departure. Bright strips crossed an already visible ribbon and two forecast cards overlapped on return. The earlier simulator check established that dates moved, but missed these problems.

The refinement in #753 replaces the midpoint strip with individual cells at their weekday positions. A separate screen transition keeps the calendar's own zoom from cutting off the fade. A fresh measurement on each opening handles an immediate return to an unchanged grid.

Reviewed the updated transition against the original build on the same iPhone 17 simulator fixture. The grid now gives way to moving weeks, and only one forecast is visible at a time. Dark-mode review exposed a dip in brightness when two partly transparent copies of the ribbon overlapped. The live band now regains its color before the drawing fades away. One dark-mode recording held a frame near landing. Repeats in light and dark mode advanced through that point. These checks do not establish device frame pacing.

- `./test --only WhereUITests/YearViewTests --only WhereUITests/WhereStylesheetTests --only WhereUITests/CalendarContentViewTests --only WhereUITests/CalendarZoomTransitionStateTests --only WhereUITests/CalendarZoomOverlayTests --only WhereUITests/YearRibbonLayoutTests --only WhereUITests/PresenceTimelineListTests --only WhereUITests/CalendarInspectionTests --no-generate` — 77 tests in eight suites passed on iOS 27.2, including rapid reversal, resize, forecast arrival, week boundaries, mirrored columns, shared days and the color handoff. The architecture and host checks passed.
- `./test --snapshots --only WhereUISnapshotTests/YearViewSnapshotTests --only WhereUISnapshotTests/CalendarContentViewSnapshotTests --only WhereUISnapshotTests/PresenceTimelineListSnapshotTests --review --timings --record never --skip-architecture --skip-host-tests --no-generate` — All 127 image comparisons passed. The reported differences from the references match the original phase 06 run.
- `./test --only WhereUITests/YearViewTests --only WhereUITests/WhereStylesheetTests --skip-architecture --skip-host-tests --no-generate --no-build` — All 27 tests passed again while recording the final dark-mode round trip.
- `./swiftformat --lint` on the changed Swift files, `./sf-symbols --lint` and `git diff --check` passed.

### Spring fold

The weekday transition in [`baa2dede4`](https://github.com/kyleve/Stuff/commit/baa2dede45ff4d9f26be2fe88cdb998a6c7518a7) moved every date together. After comparing it with the prototype on December 18, the owner chose a more pronounced fold and spring for #753.

The weeks press down and gather into a strip within their own grid. Each strip uses the month's actual length, so February 29 falls at the end of its strip in a leap year. The strips start moving toward the ribbon before the fold finishes. January leads December by 54 ms. The band compresses and rebounds in height as each month lands. One 560 ms animation drives the whole path, including the handoff to the live colors. Switching back samples the same path in reverse.

The first pass faded the calendar labels in a single frame. The calendar now has a longer fade than the ribbon. Its cells stay in place briefly while Timeline measures its header. The test checks that the grid is still partially visible during the fold and has faded away before the first strip travels horizontally.

Reviewed both directions with the same iPhone 17 fixture in light and dark appearances. The fold is visible before the strips meet. Longer layout work can still consume part of that first beat.

Repeated the checks from [device review](#device-review) on iOS 27.2 with the final timing. The eight suites passed all 78 tests, along with the architecture and host checks. All 28 YearView and stylesheet tests also passed in each appearance. The three snapshot suites passed all 127 comparisons without recording new references. The loaded year and one Timeline accessibility case had small differences within tolerance. The formatting, symbol and whitespace checks passed.

## Resume point

Use the [updated #753 install page](https://kyleve.github.io/Stuff/apps/where/pr-753/) for the remaining device check. With a dense year in dark mode, tap Show Year and switch both ways. Check the fold, the ribbon's landing, forecast visibility and VoiceOver focus. Record the result here before marking the phase complete.

## Outcome

Switching from the calendar overview to Timeline changes where dates appear. Carry each eligible month’s recorded days into their positions on the year ribbon and reverse the movement on return. Preserve gaps, shared days and each view’s scroll behavior.
