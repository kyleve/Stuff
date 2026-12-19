# 05 — Locate the stay you’re reading on the year ribbon

- Status: complete
- Depends on: None
- Shared context: [Overview](README.md) · [STU-388](https://linear.app/kve/issue/STU-388/mark-the-stay-in-view-on-the-pinned-year-ribbon) · Audit idea 6

## Which visit is this?

California appears in March and again in October. When the year appears in one fixed strip, scroll until the October stay sits halfway down the visible list below it. Two small brackets frame its dates on the strip. The circle around the emoji beside the October row grows a little stronger. The March visit keeps its normal appearance. There is no new selection or scroll destination.

The [full Timeline](../../Where/WhereUI/Sources/Primary/PresenceTimelineScroll.swift) already pins the overview in some layouts. The ribbon shows the whole year, but its colors alone cannot identify which visit the reader has reached. Use the midpoint of the scrolling area below the header as a stable reading position. This avoids jumping between several partly visible rows as their visible areas change.

## Which dates count

Use the row containing that midpoint, including its top and excluding its bottom. If the line crosses empty space, a flight, a planned stay or an estimate, clear both accents. A short first or last row that never reaches the line gets no marker. Never scroll the list to make it qualify.

[Journey items](../../Where/WhereUI/Sources/Model/PresenceJourneyItem.swift) can split a recorded stay to place another visit or a flight in sequence. For example, if an Oct 1–10 stay is shown as Oct 1–5 and Oct 6–10, reading its second row brackets only Oct 6–10. A one-day row still spans one day. On a shared date preserve all the ribbon's colored lanes.

| Illustrative midpoint as the list scrolls | Ribbon | Rail beside the list |
| --- | --- | --- |
| Oct 1–5 stay | Bracket Oct 1–5 | Emphasize the first circle |
| Flight row | No brackets | No emphasis |
| Oct 6–10 stay | Bracket Oct 6–10 | Emphasize the second stay’s circle |

## Steps

1. In the pinned, combined-band branch only, let [Timeline rows](../../Where/WhereUI/Sources/Primary/PresenceTimelineRows.swift) supply passive bounds keyed by existing row IDs. Take the [recorded card bounds](../../Where/WhereUI/Sources/Primary/PresenceJourneyRow.swift) before `cardPosition.gapEdges` padding. The outer row includes blank space that should clear the marker. Measure rows relative to the scroll content and use the live content offset and insets to locate the viewport midpoint in that space. As in [calendar measurement](../../Where/WhereUI/Sources/Primary/CalendarZoomFrames.swift), anchors alone may not update during scrolling. Retain eager sizing, IDs, scroll targets, forecast positioning and [restoration](../../Where/WhereUI/Sources/Primary/PresenceTimelineList.swift). Leave excerpts and unpinned layouts untouched.
2. Derive an optional current stay from the measured row and current `.recorded(.stay)` item. Include year, region and both displayed inclusive dates. A changed end can keep the same row ID. Clear stale values on replacement or layout loss. Keep geometry local and publish changes only when the derived stay changes. Avoid per-pixel report updates or layout feedback.
3. Pass that value down [YearRibbon](../../Where/WhereUI/Sources/Primary/YearRibbon.swift) and the matching [rail](../../Where/WhereUI/Sources/Primary/PresenceJourneyRail.swift). At [YearRibbonBand](../../Where/WhereUI/Sources/Primary/YearRibbonBand.swift) expose the combined band’s measured bounds for [06](06-calendar-timeline.md). Use [segmentRect](../../Where/WhereUI/Sources/Primary/YearRibbonLayout.swift) with the report calendar’s day ordinals and actual year length. Place bracket tips at the first day's leading edge and the last day's trailing edge. Keep strokes visible at year ends without widening short stays or covering the colors.
4. Style the outline and node in the Timeline stylesheet. Briefly ease their emphasis in place on a reading change. Replace the prior pair immediately on a fling or jump across gaps. No sweep across absent visits, entrance flourish or haptic. In static mode keep the same brackets and node with instant updates. Hide decorative marks from accessibility and hit testing.

## Acceptance and verification

For R-05 and R-08, test the midpoint in a padded gap and at the flush join between a recorded stay and its planned continuation. Test ties, missing geometry, stable IDs with changed dates, split and shared visits, one day, leap day and both year ends. Mount and scroll through repeated regions into a flight, plan and estimate. Confirm both marks always refer to the same displayed stay or both disappear. Check fast reversal, restoration and forecast arrival with the same fixtures before and after. Verify no extra scroll writes or row height changes. Unpinned, separated-region and excerpt layouts stay unchanged (X-02, X-03).

Review settled examples with a known centered row and a clear ribbon. Compare scrolling a long report on device for hitches and repeated body updates outside Timeline.

```sh
./test --only WhereUITests/YearRibbonLayoutTests \
  --only WhereUITests/PresenceJourneyItemTests \
  --only WhereUITests/PresenceTimelineListTests \
  --only WhereUITests/WhereStylesheetTests
./test --snapshots --only WhereUISnapshotTests/PresenceTimelineListSnapshotTests --review
```

## Recovery

If scrolling jumps or the marker lags, disconnect the measurement consumer and compare row IDs, frames and restoration with the original fixture. Re-enable after checking the derived value changes only at a real boundary. Verify band bounds independently before 06 consumes them.

## Scope and decisions

[US-05](README.md#user-stories) · [R-05 and R-08](README.md#requirements) · [X-01 through X-04](README.md#not-required-and-explicitly-avoided). Apply the [shared checks](README.md#implementation-checks) alongside the checks above.

The owner selected idea 6 on December 18, 2026. [Q-01](README.md#questions-and-resolutions) covers the planning horizon. The mechanics here are proposed [design decisions](README.md#shared-decisions).

## Progress

- [x] Measure the pinned layout and derive the displayed range.
- [x] Draw the brackets and accent the corresponding rail marker.
- [x] Record simulator evidence, review and publish.

## Execution record

December 18, 2026 · implementing on `codex/motion-05-timeline-position` from [the reviewed plan](https://github.com/kyleve/Stuff/commit/9db30b3df920c3ca613d829e1fae09b90a29fd63).

- `./test --only WhereUITests/YearRibbonLayoutTests --only WhereUITests/PresenceJourneyItemTests --only WhereUITests/PresenceTimelineListTests --only WhereUITests/WhereStylesheetTests --only WhereUITests/WhereFlyoverCatalogTests --skip-architecture --skip-host-tests` — 39 tests passed on iPhone 17 with iOS 27.2, including midpoint boundaries, joined and repeated stays, repinning, exact year edges, layout and restoration.
- `./test --only 'WhereUITests/PresenceTimelineListTests/pinnedReadingFollowsSplitVisitsAndClearsOverFlightsPlansAndEstimates()' --skip-architecture --skip-host-tests --no-generate --no-build` — The recorded mounted scroll test passed again, including the checks for the band’s measured size and year.
- `./test --snapshots --only WhereUISnapshotTests/PresenceTimelineListSnapshotTests --record missing --no-build --skip-architecture --skip-host-tests --no-generate` — Added the two reviewed Reading sheets with an eligible stay at the midpoint in both Standard and Flat.
- `./test --snapshots --only WhereUISnapshotTests/PresenceTimelineListSnapshotTests --review --timings --record never --skip-architecture --skip-host-tests --no-generate --no-build` — All 49 captures passed. The new sheets matched pixel for pixel. Existing iPad differences near lower rows stayed within the suite tolerance and those references are unchanged.
- `./swiftformat --lint (changed Swift files) and ./sf-symbols --lint` — Passed on the phase 05 changes.

The reading follows the actual displayed card, including interruptions in a visit. It clears over padding, flights, plans and estimates. Only the identity of the displayed stay is observable. Review added a reset on layout loss and a same-host repinning test. On the light Standard sheet the bracket span measures 267 pixels for the 96 days from May 29 through September 1. The measured band excludes labels and brackets, which allows phase 06 to use it as a destination.

Simulator coverage establishes the geometry and scroll behavior. Long-report frame pacing on hardware, a VoiceOver walkthrough and a matched Reduce Motion recording remain manual checks.

Reviewed the changes against `codex/motion-04-all-clear` and published [`c021d274b`](https://github.com/kyleve/Stuff/commit/c021d274be942d1b0f4c55ddc77c2024ebf8b0c4) in [PR #751](https://github.com/kyleve/Stuff/pull/751). The linked issue remains in review.

## Resume point

Review the published change and follow up on the device checks above.

## Outcome

A traveler can visit the same place several times in one year. Bracket the recorded dates of the stay at the middle of the scrolling list and accent its matching rail marker. Leave a gap or flight unmarked and preserve the existing scroll position.
