# 02 — Turn the calendar into a passport

- Status: blocked
- Depends on: [01 — Year facts](01-year-facts.md). The hold on [#739](https://github.com/kyleve/Stuff/pull/739) includes this phase.
- Shared context: [Overview](README.md)

## Deliverable

A full-screen, self-paced Year in Review. Someone can see when they were in California, watch those dates form their stamp, then send them back to the calendar to check July. Build the real viewer against one immutable annual value. Use a seeded preview and Flyover to judge it before [connecting the entry points](04-entry-points.md).

## Review focus

- [The first advance](#the-calendar-becomes-the-first-stamp) Can a viewer follow a shared day into the stamp and back? Losing the dates would lose the point of this transition.
- [Interruptions](#when-the-viewer-changes-course) Can someone close or advance during a reveal without a delayed impact, duplicate page or stranded overlay?

## How it works

### Open on the year

Go straight to the calendar. Let the invitation expand into the sheet of paper in about 430 ms where the source is visible. Show “Your year in color” or “Your year so far” with the cutoff, recorded days, named places and detected flights. Arrange January through December in reading order, three across on a typical phone. Keep the layout adaptable.

Unfold each month from its top edge over 410 ms with a 94 ms stagger. Let the ink travel through the year in about 1.33 seconds. Each supported plane badge blooms just after its day appears.

For two places, split the cell between their inks. For three or more, preserve the first primary's mark wherever it belongs and signal additional visits. When viewing a particular region, always give its ink priority. Treat unresolved presence alongside a name as additional unknown evidence. Missing days, unresolved presence and the future have distinct treatments and spoken labels. Include a region key.

Each month has one accessibility element with totals, chronological stays and dated badges. Tap a month for numbered days, every name on each date, unknowns and flight dates. All months returns to that calendar.

### The calendar becomes the first stamp

![Illustrative year. California marks leave the grid while other dates fade. The stamp keeps a gap for July.](illustrations/calendar-to-stamp.svg)

Trace February 18 in the [worked year](01-year-facts.md#worked-year). It is the split orange and blue cell in the third row of February. On Continue, the California part travels to the last orange tick before the short February gap. The Nevada part fades with the rest of the calendar. Open the stamp's calendar and February 18 lights up in the same cell. The longer gap at the bottom of the ring spans July.

June 1 is shared with another primary, New York. It gets a tick in both stamps. On a flight date, keep the underlying inks visible beside the plane in month detail.

| Elapsed from Continue | What moves | What stays legible |
| --- | --- | --- |
| 0–300 ms | Lift the matching marks. Fade the remaining calendar, key and planes gently into the paper. | Keep the page controls fixed. |
| 0–615 ms | Stagger departures by date over 140 ms. Each mark eases for 475 ms on a shallow arc, turning and narrowing into a radial tick. | A neutral year ring resolves beneath the moving ink. January 1 sits at twelve o'clock. Dates run clockwise with month dividers and 365 or 366 fixed slots. |
| 235–625 ms | Press the seal from a slight tilt and about 1.4× size through a small compression, then settle. | The outline, region name and year land together. Give one impact at contact, around 410 ms. |
| 320–700 ms | Count up to 231 as the caption and Show calendar arrive. | The settled number, region and one sentence explain the pattern. |

These are starting timings from the combined interactive example. Keep the identity and rhythm when tuning on device. Tap the stamp or **Show calendar** to return its dates to their exact cells. Keep the region emphasized against a quiet year, with planes and month detail available. **Show stamp** reverses the move. Neither action changes chapters. Later primary chapters open in passport mode with a short press and clockwise sweep. Back to the opener restores the full year.

### Give one fact room to surprise

After the configured primary regions, let one [eligible highlight](01-year-facts.md#which-fact-deserves-a-chapter) take a whole page. For New York, sweep a line from June 1 to August 2 across the relevant months while “63 days in a row” settles. The supporting line says Where recorded New York on those dates. For a busy month, unfold that month alone. For a first recorded visit, ink its date and seal.

Choose the highlight before writing region captions. Reserve its evidence so the preceding page can tell a different story. Omit the chapter and its progress segment when there is no distinct fact. A quiet year needs no consolation copy.

### Flights and the last page

For completed flights, reveal a count and a plane tracing a dashed arc in about 880 ms. Use endpoint stamps only for a supported pair. Use a neutral arc with missing endpoints. Show uncertain timing explicitly, including in spoken detail. **Flight dates** opens a dated list with each supported route, **Show route** returns. Resolve count and date rules with [Q-05](README.md#q-05). Skip a standalone flights page when there are no counted flights. Retain any supported calendar dates.

Let every named region land on the final page, largest visits first. Stagger stamps by about 155 ms for the example's five, then show recorded days, regions, detected flights and clear region changes. Explain shared dates when present. Use one generous stamp for a single region. For many, group the entrance into a few beats and allow vertical scrolling to every legible name and day count. With no named regions, show recorded coverage and an honest unknown label. No invented stamp.

### When the viewer changes course

Keep a segmented progress indicator, Close, Back, Replay chapter and a clear Continue or Done action. Support horizontal swipes alongside buttons. Month detail returns to its parent before changing pages. Replay chapter repeats the current reveal. Watch again returns to the opener. Done finishes the review. Close leaves an unfinished visit resumable, including on the last page. No timed page turns.

On an early Continue, settle the current layout before measuring the next move. A second action can interrupt. Resolve it against the new logical page once. Retire old overlays, delayed cues and accessibility announcements. Close always works. On resize or backgrounding, settle without a flourish and keep the current page. A retired account or data generation must lose its presentation.

Use a light pulse at select season changes, a selection tick on the reversible switch, weight at the stamp impression, a light lift and landing for flight, and one firmer final impression. Avoid a pulse per date or per stamp in a large collection. Suppress decorative sequences when motion is reduced, static, offscreen or interrupted. The story must work in silence.

## Context and constraints

[DayCell](../../Apple/Apps/Where/WhereUI/Sources/Primary/DayCell.swift) leaves evidence out of compact cells. [CalendarOverviewGrid](../../Apple/Apps/Where/WhereUI/Sources/Primary/CalendarOverviewGrid.swift) belongs to the live report. Build a read-only layout from captured dates. Reuse compatible [grid](../../Apple/Apps/Where/WhereUI/Sources/Primary/CalendarDayGrid.swift) geometry and [stamp](../../Apple/Apps/Where/WhereUI/Sources/Primary/EntryStamp.swift) drawing. Keep the existing interactive calendars unchanged.

Follow [WhereUI](../../Apple/Apps/Where/WhereUI/AGENTS.md), [Locations](../../Apple/Apps/Where/WhereUI/Sources/Primary/AGENTS.md), [calendar history](../../Apple/Apps/Where/WhereUI/Sources/Year/AGENTS.md), [shared presentation](../../Apple/Apps/Where/WhereUI/Sources/Shared/AGENTS.md), [test contracts](../../Apple/Apps/Where/WhereUI/Tests/AGENTS.md), [building-ui](../../.agents/skills/building-ui/SKILL.md) and [running-tests](../../.agents/skills/running-tests/SKILL.md).

## Steps

1. **Assemble chapters.** In `Apple/Apps/Where/WhereUI/Sources` add a review feature with a pure sequence builder and a stable screen owner. Input is 01's year value and an optional chapter key. Tell [03](03-progress.md) the chapter order for this viewing, which chapters have settled and the explicit exit action. Use keys based on meaning, such as region identity, without persisting page indices. [Continue](README.md#q-07) retains the furthest chapter even if someone navigates Back. Preserve separate detail state. Positive configured primaries come in descending day count with catalog ties. If there are none, advance directly to the next eligible chapter. Missing resume targets return to the opener.
2. **Build the settled screens first.** Use [WhereStylesheet](../../Apple/Apps/Where/WhereUI/Sources/Shared/WhereStylesheet.swift) for layout and motion, injected region tints, `regionArtworkTask` and the shared outline cache. Pair Where's paper, double-ring seals and large numbers with Standard glass controls and Flat matte surfaces. Use localized plural forms, [WhereFormat](../../Apple/Apps/Where/WhereUI/Sources/Shared/WhereFormat.swift) and generated catalog symbols. Support large text reflow, dark appearance and contrast. Provide spoken chapter position, final totals, month buttons and browsable date detail. Avoid 365 focus stops, count-up announcements and color-only meaning.
3. **Move actual dates.** Follow the measured overlay approach of [CalendarZoomTransitionState](../../Apple/Apps/Where/WhereUI/Sources/Primary/CalendarZoomTransitionState.swift). Its month targets cannot identify these marks. Measure both layouts in one coordinate space and pair visible marks by `CalendarDay` and region. Draw one noninteractive, accessibility-hidden overlay using interpolated position, angle and size. Hide each matched original exactly once. Keep flight badges separate. Reveal the destination on the matching transition completion. Remove the overlay on every exit. Reject stale completions by presentation and transition identity.
4. **Make interruptions ordinary.** Drive motion and sensory feedback from the same visible phase. Use `@MotionIsStatic` for settled capture and continuous effects. With Reduce Motion allow a brief opacity change only. If geometry is missing, clipped or changing, settle directly or fade. Keep focus on the new heading after a page change and return focus to the originating control from detail. No completion may advance someone automatically.
5. **Make the sequence reviewable.** Declare a DEBUG `WhereFlyoverProviding` extension beside the viewer, list it in [WhereFlyoverCatalog](../../Apple/Apps/Where/WhereUI/Sources/Developer/Flyover/WhereFlyoverCatalog.swift) and update the [catalog tests](../../Apple/Apps/Where/WhereUI/Tests/WhereFlyoverCatalogTests.swift) under the [Flyover contract](../../Apple/Apps/Where/WhereUI/Sources/Developer/AGENTS.md). Add previews, focused fixtures and update the [WhereUI README](../../Apple/Apps/Where/WhereUI/README.md). Include the normal year, one quiet region, no primary, a leap year, long names, many stamps and a December cutoff.

## Acceptance and verification

Run commands from the repository root. Suite names for the new feature are proposed.

| Scope | Procedure | Expected evidence |
| --- | --- | --- |
| R-03–R-07, R-09 | `./test --only WhereUITests/YearInReviewTests --only WhereUITests/WhereFlyoverCatalogTests` | Exact chapter order, captions and totals for the worked year. No duplicate highlight. No phantom pages or lost stamps in sparse and dense years. Back and Replay never emit a finish or erase the furthest settled chapter. |
| R-03, R-04, R-08 | Keep one mounted viewer in that suite. Interrupt advance, reverse, replay and resize with controlled completions. Inspect the date pairs, focus and feedback events. | February 18 survives both directions, June 1 appears in both stamps and July stays quiet for CA. Check a leap day, three names and a mixed known and unknown day in separate fixtures. No duplicate ink, stale cues or extra advances. |
| R-08, X-02 | `./test --snapshots --only WhereUISnapshotTests/YearInReviewSnapshotTests` and review `whereThemeSnapshot` sheets. Run `./swiftformat --lint`, `./sf-symbols --lint` and `./xcstrings --lint`. | Legible settled opener, stamp, detail, trivia, flights and finale in both themes. Include narrow, dark and large-text cases. Catalog, formatting and live calendar boundaries hold. |
| R-03–R-06, R-08 | On a haptic-capable phone, open the [live inspector](../../Apple/Shared/Flyover/README.md) and record the first advance, reverse, interruptions and finale with the fictional year. Repeat with VoiceOver and Reduce Motion. Inspect motion at normal speed and frame by frame. | Dated marks travel continuously without a blank frame or jump. Impacts agree with visible contact by feel. Buttons reach every action. Reduced motion has no sweep, spin or flight. Record device, settings and limitations separately from snapshots. |

## Recovery

Discard transient animation state on cancellation. If artwork is late, retain the name and use the existing symbol fallback. If the story is invalidated, close safely and let the entry point request a fresh opening. Never mark an interrupted transition complete.

## User stories and requirements

[US-01–US-03](README.md#user-stories) use [R-03–R-09](README.md#requirements) for self-paced navigation, motion, facts, accessibility and stable viewing. See [Q-01](README.md#q-01), [Q-02](README.md#q-02) and [Q-03](README.md#q-03).

## Not required and explicitly avoided

[X-01–X-04](README.md#not-required-and-explicitly-avoided) keep editing, new tracking, flight inference and forced playback out of the viewer.

## Decisions and revisions

2026-12-18 — The owner selected the combined calendar and passport experience, emphasized the first transition and asked for trivia and haptics. Timing and chapter pacing above are proposed native treatments.

## Progress

- [ ] Verify 01 and incorporate the post-#739 decision.
- [ ] Build and exercise the viewer, motion and feedback.
- [ ] Review the device evidence, verify checks and publish.

## Execution record

Not started.

## Resume point

Revisit flight copy, date identity and chapters when [01 revises the facts](01-year-facts.md#what-must-wait-for-739). Recheck the delivered values and test inputs before implementation.

## Outcome

Not started.
