# 02 — Inspect a day and open its saved items

- Status: complete
- Depends on: [01 — Broadway tooltip container](01-tooltip-container.md)
- [Overview and decisions](README.md#questions-and-resolutions) · Q-01, Q-04–07

## Summary

A crowded cell in Your Year or a Locations calendar leaves little room for flight details and saved items.

1. **Tap to inspect a day or hold and drag to compare dates.** Lifting keeps the card open and a plain swipe still scrolls.
2. **Open attachments for the selected date from its card.**

## Where day inspection applies

The original [month summary](03-month-ranges.md) also used these facts. [Plan 04](04-direct-month-zoom.md) keeps inspection in the full-size calendar.

This delivers [R-01–04 and R-07](README.md#requirements) for US-01, US-03 and US-04, while preserving R-06.
Respect [X-01–03](README.md#scope-boundaries).

Follow the [Where contract](../../Where/AGENTS.md), [date rules](../../Where/Guidance/dates.md), [calendar contract](../../Where/WhereUI/Sources/Year/AGENTS.md), [presentation rules](../../Where/WhereUI/Sources/Shared/AGENTS.md) and [test contract](../../Where/WhereUI/Tests/AGENTS.md).
UI paths below start in [WhereUI Sources](../../Where/WhereUI/Sources).

## Build the day facts once

A second attachment can change the card without changing a single badge.
Likewise, a flight can gain more precise timing on the same dates.
`CalendarModel.LoadID` describes grid markers and cannot establish that inspection content is current.

### Group existing evidence metadata

Extend [EvidenceReader](../../Where/WhereCore/Sources/Evidence/EvidenceReader.swift) with metadata grouped by `CalendarDay`, using the same year interval and aggregator calendar as `dayKeys(for:)`.
Share the grouping with that existing API.
Retain all records, including notes with no file.
Preserve deterministic display order, breaking capture-time ties by ID.
Keep bytes lazy.

### Publish one consistent result

In [YearReportModel](../../Where/WhereUI/Sources/Model/YearReportModel.swift), replace the existing evidence key read with that one grouped read.
Derive the public key set from the same publication.
Keep the existing activation, committed-write and year refresh paths.
Clear on year switch.
Guard success and failure against cancellation, superseded requests, lifecycle changes and switching away and back.
Preserve last good same-year data on failure, mark it stale and surface retry.
Distinguish initial loading or error from confirmed absence.
Keep errors in the owning model and use existing restricted logging.

### Match the visible grid

Add a small presentation value per date under Model.
Share the region and membership calculation with [MonthGridView](../../Where/WhereUI/Sources/Primary/MonthGridView.swift).
Preserve canonical order, multiple recorded regions, certain and possible plans, assumed home, attention, and hidden planning.
Match region focus for presence.
Flights and saved items stay date-wide like the badges.
For example, if October 14 includes California and New York, the California calendar shows California and still offers both of that day's saved items.
Label that scope in a focused calendar.
Empty focused days can say there is no activity for this region.
Avoid claiming the person was nowhere.

### Preserve flight history

Index `report.completedFlights` by `completedDays(in: report.calendar)`, using the same membership for badges and details.
Order multiple flights by start with a stable tie break.
Reuse or extract [FlightJourneyDetails](../../Where/WhereUI/Sources/Primary/FlightJourneyDetails.swift) formatting.
Identify observed travel periods, dates when crossing midnight, uncertain timing and later ground observations separately.
Never bridge gaps, infer an airport or present observations as exact landing times.
Pending flights stay out.
Dismissing a correction leaves history intact.

### Keep movement inexpensive

Compose from current report inputs, including actual records, scan results, focus and visible planning.
Derive heavy indexes when those inputs change.
During movement look up the selected day in memory.
Keep pointer coordinates separate from the day value so movement inside one cell only repositions the card.
Read fresh data for an open card even when geometry and badge keys are unchanged.
Show a concise partial-data indication if a source is unavailable.
Keep usable facts and retry through the owning refresh.
With confirmed empty data show the date and an honest empty message.

## Install and style the host

Apply Broadway's container to [MainTabs](../../Where/WhereUI/Sources/MainTabs.swift) around the tab content, beneath the Broadway root and before the welcome accessibility mask and overlay.
Both navigation paths must reach it.
Supply the same wrapper for interactive standalone preview, Flyover and hosted test roots that bypass MainTabs.
Avoid nesting another host around a production grid.

A day tooltip covers only part of the calendar.
Keep the calendar and any visible Locations cards updating normally while it is open.
Showing a tooltip leaves `LocationsContent.isCardSurfaceUncovered` unchanged.

At that layer, adapt `AdaptivePaneGeometryReader` and `unobstructedBounds(near:)` to 01's placement input.
Keep target, pane exclusions and safe bounds in the same coordinates, including injected lab regions.
The tooltip can extend beyond a month tile or scroll view.
Supply the actual unobscured calendar viewport separately so the pointer stays on a visible part of the selected day.
Keep it clear of physical divisions and occlusions.
Check toolbar, bottom mode picker and tab bar overlap in the actual hierarchy.
Do not introduce another system reserved-region reader.

Add a tooltip style to `WhereStylesheet`.
Resolve the fill from the theme and `traits.accessibility.isReduceTransparencyEnabled` when slicing.

| Theme | Default | Reduce Transparency |
| --- | --- | --- |
| Standard | Frosted glass with 10% system background tint | Frosted glass with 80% system background tint |
| Flat | Opaque matte background | Opaque matte background |

Use the semantic background color in light and dark appearances.
Apply the tint once across the whole silhouette. Avoid stacking the two tints when the setting changes.
The material underneath may itself respond to accessibility settings. Respect that system behavior.
Keep the foreground fully legible over dense calendar text and changing region colors.
Update an open card without losing selection, focus or its current action.
Resolve Reduce Motion separately so either motion policy works with either tint.
Continue to resolve larger type and contrast in the stylesheet.

Follow the outside outline treatment in `Shared/MatteSurfaceModifier.swift`.
Reuse compatible matte styling for Flat without doubling its existing shadow or adding glass.
Supply one tight and one diffuse shadow in total.
Keep selection visible with an outline distinct from today and missing-day markers.
Let text wrap and large content scroll.
Use generated localized strings, SFSafeSymbols and Where formatting.
Add production-shaped previews and theme coverage.

## Touch and accessibility

In `Primary/CalendarContentView`, own transient selection separately from zoom and scroll targets.
Pass inspection only into live `CalendarDetailMonths`.
Gather actual day bounds from `CalendarDayGrid` in one shared viewport space.
Reuse that mapping for hit testing and the selected source rect.
Account for scrolling and clipping.
Ignore headings, padding, blank slots, footers, estimate tiles, compact cells and moving `CalendarZoomTile` copies.
Keep eager grid measurement and existing zoom preferences intact.

| Input | Expected behavior |
| --- | --- |
| Tap a real date | Open immediately, including on unmarked dates. Retarget an open card in one tap. |
| Swipe before the brief hold qualifies | Let native scrolling win. Cancel pending inspection. Pinch must still reach the existing zoom handler. |
| Hold, then slide | Open on the initial date at recognition. Track across rows and visible months. Keep the active cell highlighted. Move the card and tip continuously with the finger within the cell and change contents at the next real cell. Keep the last valid selection through gaps. |
| Lift | Settle the pointer on the last valid cell. Keep the card and its controls live. Suppress any trailing tap. |
| Cancel or lose the source | End tracking and dismiss. Restore scrolling even on interruption. |

Recognize taps and sequence a brief press into a drag on the common calendar surface.
Keep tracking the original touch even when the card passes beneath the finger.
A zero-distance drag that claims every initial touch would break ordinary scroll.
Tune hold tolerance on device.
If arbitration fails, use a narrowly scoped recognizer bridge with explicit failure and cancellation rules.
Retest scroll, pinch and controls before landing it.

Dismiss on close, escape, outside tap, user-initiated calendar scroll, zoom start, invalid selection, changed year or region, tab or timeline switch, covering presentation, scene deactivation or departure.
On resize recompute placement if the source remains visible.
Guard cleanup by source identity during overlapping Locations transitions.
Never let a tooltip persist over the welcome or a different calendar.

### Revealing a day with VoiceOver

Keep one spoken month with the existing summary.
Add **Inspect days** on the detailed month, opening its first visible real date.
If only the heading or footer is visible, reveal the nearest date.
Provide previous and next date actions across the months rendered by `CalendarModel.visibleMonths`.
Stop at the first and last available dates.
Announce the selected date and details, expose separate buttons and restore focus to the originating month on close when available.
Avoid repeated announcements for movement inside one date.
Preserve zoom focus handling.

At large text sizes the middle of a month can be offscreen even after scrolling to its heading.
[CalendarDetailMonths](../../Where/WhereUI/Sources/Primary/CalendarDetailMonths.swift) already lays out all the rows.
Use their measured positions to reveal the requested day while retaining the month and estimate scroll targets.

1. Keep the pending date in `CalendarContentView` while the calendar scrolls. The old card can disappear when its cell leaves the viewport.
2. If the day needs revealing, use [BScrollPosition](../../Shared/Broadway/BroadwayUI/Sources/BScrollPosition.swift)'s `scrollTo(id:anchor:)` on the existing month target. Center a month that fits. For a taller month, choose a vertical alignment that brings the row toward the center of the unobstructed viewport. Clamp to top or bottom near the ends. Keep the date out of saved scroll state.
3. Confirm the requested cell is visible in the current layout before presenting and focusing it once. Cancel on a newer request, a user scroll, a context change or a planning update that removes the requested month. Ignore late layout callbacks for a cancelled request.

## Open the right items

Expose **View attachments** with a localized count only when the date has saved records.
Explain that notes are included.
Keep the action separate from each flight.
Capture the selected logical date on activation and hand it to a stable calendar presentation owner before clearing inspection.
Use a sheet with its own navigation stack, mounted above replaceable pane content where necessary.
Keep the route independent of the tooltip's view lifetime.

Resolve the selected date against the live metadata, including while the list is open.
Clear the route on a change of year or calendar owner.
Show that day's items with [EvidenceRow](../../Where/WhereUI/Sources/Evidence/EvidenceRow.swift).
A single result can open directly through the same check as a row tap.
Return to the same calendar location with the tooltip dismissed.
Keep the whole-year Settings list intact.

A capture at 11:30 p.m. on October 14 in California can read as October 15 on a phone set to New York time.
Make the grouping calendar available to WhereUI through `EvidenceReader`.
For the calendar viewer, pass that Gregorian calendar and its time zone to [WhereFormat](../../Where/WhereUI/Sources/Shared/WhereFormat.swift) for the row, its VoiceOver label and the detail heading.
All three must agree with the date used to select the item.

### Check the date when opening an item

An October 14 list can still show an item after another device has moved it to October 15.
The existing [EvidenceDetailModel](../../Where/WhereUI/Sources/Model/EvidenceDetailModel.swift) holds the original record and loads bytes by ID alone.
That can pair an old heading with another day's file. A deleted record and a note without a file can both return no bytes.

Add a detail read to `EvidenceReader` for the selected `CalendarDay` and item ID.
Use one [WhereStore.readSnapshot](../../Where/WhereCore/Sources/Persistence/WhereStore.swift) for both reads.
Look up `evidence(withID:)` first and derive the day from its current `capturedAt` in the same aggregator calendar used for grouping.
Only read `evidenceBlob(for:)` if the record exists and still belongs to that day.

| Result | What the traveler sees |
| --- | --- |
| Missing or moved | The item is unavailable for this date. Refresh the list and stay on the selected day. |
| Matching record | Show the current heading, note and preview together. A record with no bytes still shows its metadata and note. |
| Read failure or conflicting write during the snapshot | Offer retry without showing a partial result. Repeat the whole check on retry. |

Reuse the presentation in [EvidenceDetailView](../../Where/WhereUI/Sources/Evidence/EvidenceDetailView.swift) with the validated record and optional bytes.
Avoid a second ID-only fetch from its existing load task.
Use the scene's existing change and activation signals to recheck the open item, even if only its bytes changed.
Discard superseded results, including errors, after dismissal, replacement or a newer request for the same item.
Invalidate the displayed detail when the item leaves the selected date.

Update WhereCore and WhereUI READMEs for the read API and day behavior.
Check related localized guidance.
Follow screen registration rules for any new top-level destination.

## Acceptance and verification

From the repository root, use [running-tests](../../.agents/skills/running-tests/SKILL.md) and its [snapshot workflow](../../.agents/skills/running-tests/references/snapshots.md).
Commit each verified step with its coverage.

| Coverage | Procedure and observable pass condition |
| --- | --- |
| R-04, X-01 | Run `./test WhereCoreTests` and `./test WhereUITests`. Extend EvidenceReaderTests and YearReportModelTests. Cover local midnight, DST, selected-year boundaries, two items on one date, a note, same-key edits, empty results and failure with retry. Gate reads and release stale results after newer success, A→B→A year changes and deactivation. Badge, item count and action must agree. No blob read before detail. |
| R-04, X-01 | Delay the list refresh. Move the same ID from October 14 to 15 or delete it before opening it on the 14th. Expect unavailable and zero blob reads. Keep a real note readable. Replace the file on the same day, including a bytes-only change. Check the refreshed preview and discard a late result after dismissal or reselection. |
| R-04, R-07 | Group the late October 14 capture in Pacific time with the device set to Eastern time. Verify October 14 on the card, row, spoken label and detail. Check both entry points and retain Settings coverage. |
| R-04 | Use the external commit setup in [SwiftDataStoreTests](../../Where/WhereCore/Tests/SwiftDataStoreTests.swift) to exercise a change between the record and file reads. Reject the mixed result, then retry with current data. Cover both the single-item shortcut and a row tap. |
| R-03, R-04 | Test hit mapping with a non-Sunday week start, blanks, uneven rows, scroll offsets and adjacent visible months. Exercise multiple and gapped flights, uncertain arrival, dismissal, focus, hidden plans and empty days. Change content under an open card. Check the latest details and item IDs. Verify rapid dragging causes no additional store reads or whole-year rebuild per pointer sample. |
| R-01, R-06, R-07 | Mount both entry paths. Retain CalendarContentViewTests, month summaries, estimate, zoom, restoration and layout guards. Exercise compact push, split selection replacement, resize, tab changes and welcome interruption. Change a visible region count with the tooltip open. The Locations card updates as usual. Verify item selection, detail and return at runtime, including note-only, deleted and failed preview cases. |
| R-06, R-07 | With VoiceOver and a month taller than the viewport, reach its first, middle and last rows. Step both ways across a month boundary past an estimate. Check both ends of the available dates. Interrupt a reveal by scrolling or removing the plan that made a future month available. No stale focus returns. Check escape, focus return and month restoration after remount. |
| R-02, R-03, R-07 | Record a real touch sequence on a phone. Compare quick vertical swipe, short hold, diagonal scrub through a gap, rapid reversal, lift, inside button, outside tap and pinch. Check continuous movement, no repeated entrance, no lost action and no stuck scrolling. Repeat with Reduce Motion. |
| Appearance | Add a tooltip comparison sheet via `whereThemeSnapshot` and an integrated calendar case. Run `./test --snapshots --only WhereUISnapshotTests/CalendarContentViewSnapshotTests` plus the new suite if separate. Record then assert separately. Inspect Standard and Flat, light and dark, accessibility text, both pointer edges, outline and shadows. Check an injected occlusion. |
| R-02, R-07 | Extend `WhereStylesheetTests` to verify that Reduce Transparency strengthens the tint, Flat stays opaque and motion changes independently. Compare the same mounted date over colored bands with Reduce Transparency off and on. Inspect the resolved style against the 10% and 80% design values at review time. System material also affects rendered pixels. Toggle while open, then drag and activate the attachment button. Check the pointer, contrast, selection and action throughout. |
| Integration | Run `./swiftformat --lint`, `./sf-symbols --lint`, `./xcstrings --lint`, `./test --architecture-only` and affected `./test`. Review actual selections and record counts, captures and outstanding device checks. |

## Recovery and progress

If a card disagrees with a badge, compare logical date, input publication and focus before changing either renderer.
If movement interferes with scroll, isolate recognition on the mounted grid.
Keep the independently verified read and host work while fixing the gesture.
No persisted data needs rollback.

The December 4 answers Q-01 and Q-04 settle touch intent and date ownership.
The December 4 glass revision Q-06 sets the two Standard tint opacities. Flat follows its existing opaque theme contract.
Sheet routing, focus traversal and gesture implementation are proposed means to those ends.

- [x] Verify grouped metadata and shared day facts.
- [x] Integrate the themed host, gestures, accessible inspection and attachment route.
- [x] Verify, review and publish with visual and runtime evidence.

**Execution record and outcome.** Implemented in [PR #656](https://github.com/kyleve/Stuff/pull/656) with the host from `ef14b0d2d`. A tap inspects a measured date. A long press starts tracking after 0.25 seconds. A normal swipe remains with the scroll view. Toolbar, tab and year changes cancel a pending inspection. The location cards continue updating under the tooltip. Only opening the attachment sheet invokes the normal covered-screen rule.

On December 14 the calendar, stylesheet, year report, grouped evidence and attachment checks passed on iPhone 17, iOS 27.2. A Broadway clipping failure in the combined run was fixed and rerun in [01](01-tooltip-container.md#recovery-and-progress). The 40-test rerun included same-year retry, stale item, changed bytes and background reactivation cases. Review added a guard to hide an old preview immediately if its saved date changes before a new read finishes.

Recorded and checked the day and saved-items iPhone references in `CalendarInspectionSnapshotTests` and `CalendarAttachmentsViewSnapshotTests` with `./test --snapshots` and `--record never` after recording. Theme comparisons for both scales are in 03. These are synthetic fixtures. The hosted activation checks do not simulate a finger, a screen reader or a physical fold.

**Resume point.** [03](03-month-ranges.md) can reuse the measured source, daily facts and date-scoped attachment route. Confirm the hold duration, VoiceOver focus and document gestures on hardware.
