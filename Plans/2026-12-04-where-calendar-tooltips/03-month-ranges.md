# 03 — Read a month in ranges and zoom on demand

- Status: complete
- Depends on: [02 — Day inspection and attachments](02-day-inspection.md), which includes [01](01-tooltip-container.md)
- [Overview and decisions](README.md#questions-and-resolutions) · Q-02–04, Q-06, Q-07

## Summary

Monthly totals hide when a visit began, ended or overlapped another trip.

1. **Group uninterrupted stretches in a month card.** Travelers could also open saved items for individual dates.
2. **Zoom from the card to the selected month.** Phase 04 removed the card and kept the zoom focus fixes.

## Scope of the original month card

> Historical record of `ce3e1a8f5` in [PR #656](https://github.com/kyleve/Stuff/pull/656).
> [Plan 04](04-direct-month-zoom.md) replaces month inspection with direct zoom. The zoom focus fixes remain in effect.

This delivers [R-05 and R-06](README.md#requirements) for US-02 and reuses R-01, R-02, R-04 and R-07 for US-01–04.
[X-01–03](README.md#scope-boundaries) apply.
Only overview month activation changes.
The estimate keeps its direct action.

## Range rules

A region tally cannot explain when a visit happened.
A timeline stay can overlap another stay.
Start with the ordered real days of the tapped `CalendarMonth` and the [day facts from 02](02-day-inspection.md#build-the-day-facts-once).
Add a pure grouping operation beside [CalendarModel](../../Where/WhereUI/Sources/Model/CalendarModel.swift).

1. For each date, compare the displayed recorded region set and the visible per-region planning memberships, including certainty and assumed home. Use typed values. Day number, today styling, week boundaries, colors and formatted strings have no bearing on equality.
2. If the date has any completed flight, saved record or attention flag, end the current run. Emit **one** row for that date with all applicable information. Even consecutive event dates stand alone. Keep each day's own attachment action. Use the same supported travel periods and uncertainty treatment as the day card.
3. Otherwise extend the previous ordinary run only when the calendar days are consecutive and their display facts match. Start a new run after an event even if the stay on both sides is identical. Keep empty runs, including the entire month when appropriate. Never merge across a month boundary. Use logical day adjacency.
4. On refresh, regroup when the displayed facts or event membership change. Refresh details and actions even if the boundaries stay identical. Keep a partial-data or retry indication from 02 while a source is unavailable.

In the [illustrated October](calendar-tooltips.png), California on **1–13** and New York on **15–31** surround **14**, a flight day with two saved items.
Add a note on the 20th without changing anyone's location.
The last run becomes **15–19**, **20** with one saved item, **21–31**.
Removing that note rejoins the run.
An attention flag on the 14th adds text to the existing row and keeps the total at 31 dates.

### When two plans share a date

Consider a future October with exact California dates of October 1–14 and New York dates of October 14–31.
Both plans include the 14th. [PlannedStayOverlap](../../Where/WhereCore/Sources/Forecasting/PlannedStayOverlap.swift) calls this a travel day.
With planning visible and no other activity, **Your Year** shows 1–13 in California, 14 in both regions and 15–31 in New York.
The **California** calendar shows 1–14 in California and 15–31 with no California activity.
Use the same visible memberships as the day card. The overlap alone supplies neither a completed flight nor an attachment action.

## Activation and zoom

[CalendarOverviewMonthButton](../../Where/WhereUI/Sources/Primary/CalendarOverviewMonthButton.swift) currently expands immediately.
Change its live button to select the month by first logical day. Supply the full tile and current viewport so the pointer can follow the [visible portion](01-tooltip-container.md#3-fit-the-card-after-measuring-it).
Retain the tile's zoom frame and rejection feedback.
Pass selection through the overview grid and scroll view to the stable calendar owner.
Never attach live presentation to zoom copies.

Replace the previous card on another month tap.
Keep the underlying calendar updating while the card is open.
Inspection alone must leave mode, position and preferences unchanged.

Render a localized month and year heading, close control, divided date ranges and **Show month** in the shared shell.
Reuse the [day tooltip fill](02-day-inspection.md#install-and-style-the-host) across the heading, scrolling rows and footer.
Keep the list background clear so the shell supplies one continuous surface through the pointer.
Use the calendar's date formatting.
Keep labels clear for one date, many dates, no visible presence and overlapping regions.
Wrap or stack long rows.
Bound the scrolling list, keep close and zoom reachable and reset the list position on month replacement.
Preserve reading position on an ordinary refresh when possible.
Give each attachment action its date in spoken output.
Pass the row's date through [the same attachment check as a day tap](02-day-inspection.md#check-the-date-when-opening-an-item) and return to overview at the same position.

For **Show month**, recheck availability at activation and invoke the existing [CalendarContentView](../../Where/WhereUI/Sources/Primary/CalendarContentView.swift) expansion through `changeZoom` with the selected month target.
Dismiss before a successful zoom so the floating card cannot travel with a tile copy.
Preserve scroll alignment, saved mode, animation, focus and the Reduce Motion crossfade.
Keep independent toolbar and pinch routes.
Clear inspection when either changes mode.
The separate estimate target must still expand directly.

### Unavailable months

For gray tiles, the proposed default is to show the summary and explain why full detail is unavailable. Keep **Show month** actionable. Route a rejected expansion through [CalendarPresentationState.expand](../../Where/WhereUI/Sources/Primary/CalendarPresentationState.swift) so the tile still gives its haptic, shake or reduced-motion pulse and announcement. Stay in overview with the explanation visible. Reconcile availability if planning changes while the card is open. Use the same availability rule as `CalendarModel.visibleMonths`. Keep the tile's selected outline distinct from rejection feedback. This moves rejection feedback to the expansion attempt and preserves access to all twelve summaries.

### Accessibility and guidance

Keep the existing spoken month summary, including badges within stay spans as checked by `CalendarMonthAccessibilityTests`.
The new range rules apply only inside the tooltip.
Change the activation hint to inspection and move focus into the card.
Support escape and restore focus to the tile on dismissal or to the expanded month after zoom.

During the [zoom fallback fade](../../Where/WhereUI/Sources/Primary/CalendarZoomTransitionState.swift) the destination becomes visible before [CalendarScrollView](../../Where/WhereUI/Sources/Primary/CalendarScrollView.swift) exposes it to VoiceOver.
Restore focus once, according to how the zoom started.

- If a zoom phase began, let `finishZoom` restore focus. This covers moving tiles and the fallback fade when destination measurements never arrive.
- If no phase began because of Reduce Motion or missing source geometry, focus the selected month once the live destination is laid out and accessible.

Cancel pending focus on interruption, including a switch to Timeline. A late completion must leave the new screen's focus alone.
Keep non-color cues for events and unavailable detail.
Update localized copy, previews, the [WhereUI README](../../Where/WhereUI/README.md) and any instructions describing immediate expansion.
Follow [calendar](../../Where/WhereUI/Sources/Year/AGENTS.md), [theme](../../Where/WhereUI/Sources/Shared/AGENTS.md) and [test](../../Where/WhereUI/Tests/AGENTS.md) contracts.

## Acceptance and verification

Run from the repository root using [running-tests](../../.agents/skills/running-tests/SKILL.md).

| Coverage | Procedure and observable pass condition |
| --- | --- |
| R-04, R-05 | Run `./test WhereUITests`. Test the October split and rejoin, leap February, empty and fully flagged months, multiple regions, a change in plan certainty, assumed home, hidden plans, focus and adjacent events. Expanding the ranges back to dates reproduces the original ordered days exactly once. Adjacent ordinary runs differ. Every action resolves to its own date. |
| R-04, R-05, R-07 | Check both calendars in the [shared date example](#when-two-plans-share-a-date). Move the departure and arrival to the 15th while the card is open. Verify the new ranges in the card and memberships in the underlying grid, with no invented flight or attachment. |
| R-01, R-06, R-07 | Update [CalendarContentViewTests](../../Where/WhereUI/Tests/CalendarContentViewTests.swift), including the direct November and March activations and `selectMonth`. Mount 01's host in every affected harness. Use an exact action label and role or scoped identifier. Prefix matching can confuse the card heading with the tile or **Show month** with the toolbar's **Show Months**. Assert inspection first, then activate **Show month**. Retain repeated zoom, resize, restoration, estimate and reduced-motion assertions. Keep model availability and month accessibility guards. Verify unavailable feedback and a planned month becoming available or unavailable mid-inspection. |
| R-02, R-05, R-07 | Extend CalendarContentView snapshot subjects and the theme sheet from 02. Run `./test --snapshots --only WhereUISnapshotTests/CalendarContentViewSnapshotTests` plus any separate sheet suite. Inspect and assert after recording. Cover a first or last column, the opposite pointer edge, an empty month, mixed ranges, long content and accessibility text. Confirm the tip points to the tapped tile, shadows are intact and the final action is reachable. |
| R-02, R-07 | Compare the same dense month at 10% and 80% Standard tint in light and dark appearances. Toggle Reduce Transparency partway down the list. The fill updates without resetting the scroll position or focus. Verify readable dates and working actions. Flat stays opaque in both settings. |
| R-04, R-06, R-07 | Exercise Your Year and Locations on phone and split layouts. Tap, replace, dismiss, scroll inside a dense card and open a note and a file on different dates. Move or delete an item before opening its stale row and confirm the date check from 02. Close each viewer and verify overview position. Pinch, toolbar and estimate must still work. Reopen to verify independent zoom memory. |
| R-06, R-07 | Extend [CalendarZoomOverlayTests](../../Where/WhereUI/Tests/CalendarZoomOverlayTests.swift) and CalendarContentViewTests. Verify one focus transfer to the selected month after moving tiles, a missing-destination fade, missing source geometry and Reduce Motion. Check with VoiceOver, including Reduce Motion. Switch to Timeline during zoom and verify no late announcement or focus change. |
| Integration | Run `./swiftformat --lint`, `./sf-symbols --lint`, `./xcstrings --lint` and affected `./test`. Inspect changed references and record results and runtime limits. |

## Recovery and progress

A wrong target after zoom can result from using the previously restored month.
Trace the tapped logical key through the existing expansion path.
If necessary revert the activation switch with its hint and tests together while fixing it.
The day flow remains independently usable.
No preference migration is needed.

The December 4 user answers Q-02 and Q-03 select explicit zoom and complete ranges.
The December 4 revision Q-06 applies the same glass treatment at both scales.
The unavailable-month treatment above is a proposed integration detail.

- [x] Verify range partitioning and live updates.
- [x] Integrate month activation, accessible actions and existing zoom.
- [x] Verify both scales together, review and publish.

**Execution record and outcome.** Implemented in [PR #656](https://github.com/kyleve/Stuff/pull/656) using the day flow from `bfd6c2467`. Tap a tile for every date in the month. Each flight, attachment or attention date stands alone. **Show month** rechecks availability. Pinch, toolbar and estimate paths retain their independent commands. The mounted August test switches planning on, off and on without losing the summary.

On December 14, 95 calendar and BroadwayUI tests passed on iPhone 17, iOS 27.2, including repeated zoom and resize at 402 and 1210 points with both motion settings. During the first Reduce Motion run, the live scroll view lost the November command before its targets mounted and showed January. After the destination reports its frames, an offscreen target now gets one further scroll command. Tests cover cancellation and a single focus transfer.

Review also found two integration races. A replacement binding can have an equal selection. The mounted source now clears its current binding on displacement. A user can close an unavailable attachment while the scene reconciles its saved dates. The refresh survives that dismissal and still validates the scene revision. Both cases have regression tests.

The iPhone calendar and theme snapshots use a September travel fixture. The dense month scrolls and the comparison sheet exposes the flight and date action. Reviewed the changed iPhone and iPad accessibility hints for all twelve tiles. The PR records the exact verification commands. A further 92 WhereUI and WhereCore tests passed, including both adaptive layouts, year, evidence, theme and presentation checks. SwiftFormat, SF Symbols, Xcode string serialization and architecture checks passed.

**Resume point.** Review the implementation and captures on PR #656. Verify touch arbitration, live VoiceOver focus and document interaction on hardware before closing STU-365 after merge.
