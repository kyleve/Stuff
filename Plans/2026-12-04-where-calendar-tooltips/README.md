# Inspect a day or month in Where

On October 14 you flew and saved two items.
Today you can see a plane and a paperclip, but you have to leave the calendar to find out more.
Tap the 14th to see the regions and flight, then open that day's attachments.
To explore the surrounding days, hold briefly and slide.
Lift your finger and the card stays where you left it.

In the year overview, tap October.
One card tells the story of the month in three rows.
You spent October 1–13 in California, traveled on the 14th and spent October 15–31 in New York.
Open the same two items here, or choose **Show month** to zoom to October.

![Illustrative day and month tooltips for the same October trip](calendar-tooltips.png)

This layout sketch uses fictional data and the original solid fill to show placement.
The left card points down at a day.
The right card shows how the pointer can move off center to reach a month near an edge.
Copy, spacing and spring tuning are provisional.

## Glass and Reduce Transparency

In Standard, the region colors show softly through the tooltip as it moves.
Blur the calendar behind the card and its pointer, then tint both with the system background color.
Use **10% tint opacity** by default and **80%** with Reduce Transparency.
Keep text, icons and controls crisp in both cases.
Flat keeps its opaque matte surface in either setting.

![Illustrative comparison of the same October 14 tooltip with 10% tint and with Reduce Transparency at 80%](calendar-glass.png)

The comparison simulates the material. The percentages describe the tint layer, independent of how iOS renders the underlying blur.

## Planning checkpoint

The December 4, 2026 request covers design and planning for both calendar scales and a reusable presentation API.
The user requested implementation of all three steps on December 14, 2026.

Discovery at `03ead0466` and the initial design review are complete.
[STU-365](https://linear.app/kve/issue/STU-365/inspect-days-and-month-ranges-in-where-with-interactive-calendar) tracks delivery.
The December 4 follow-up selected the glass treatment in [Q-06](#questions-and-resolutions).
On December 14 the user requested attachment validation and accepted the placement, accessibility and month test improvements from the review against `0bf7d8a5a`.
All seven decisions are settled, including [Q-07](#questions-and-resolutions) on live updates behind tooltips.
All three steps are implemented on `plan/where-calendar-tooltips` in [PR #656](https://github.com/kyleve/Stuff/pull/656). STU-365 is In Review. The numbered plans record evidence and the [final resume point](03-month-ranges.md#recovery-and-progress) lists the remaining device checks.

## User stories

| ID | What someone should be able to do |
| --- | --- |
| US-01 | Inspect any day, compare nearby days by touch and still scroll normally. |
| US-02 | Understand the whole month at a glance, open a particular day’s saved items and zoom to that month. |
| US-03 | Read the same accurate travel information and reach the same actions at either scale, including with VoiceOver. |
| US-04 | As an app developer, choose where interactive tooltips appear above clipped descendants and supply the content and style. |

## Requirements

| ID | Behavior | Stories | Plans |
| --- | --- | --- | --- |
| R-01 | BroadwayUI exposes `.tooltipContainer()`. The nearest host presents one interactive card across intermediate clipping boundaries. Separate roots operate independently. | US-04 | 01, 02 |
| R-02 | Use the [theme and accessibility treatment](#glass-and-reduce-transparency) on both cards. Keep rounded corners, an attached chevron pointing at the source, a continuous outside stroke and two shadows. Fit the visible space. Grow and fade in, shrink and fade out with a spring. Slide the same card as the target moves. | US-01–04 | 01, 02, 03 |
| R-03 | Tap any real day, or hold briefly and drag in any direction. Follow the finger, keep the last date on lift and allow ordinary swipes to scroll. | US-01 | 02 |
| R-04 | Show the date, visible regions, planning qualifiers, attention state, completed flight details and a separate action for that date’s saved items, including notes. Check the current record still belongs to that date before loading its file. Handle multiple, missing, changing and empty results. | US-01–03 | 02, 03 |
| R-05 | Tapping a month opens chronological, inclusive ranges covering every date exactly once. Separate changes of stay or plan and isolate each flight, attachment or attention date. | US-02, US-03 | 03 |
| R-06 | **Show month** uses existing expansion and availability. Preserve pinch, toolbar, estimate navigation, zoom preferences and scroll restoration. | US-01, US-02 | 02, 03 |
| R-07 | Support Your Year and region calendars, compact and split layouts, both themes, larger text, VoiceOver, Reduce Transparency and Reduce Motion. Keep visible UI updating behind the tooltip and actions usable after release. Clear obsolete cards and restore context on return. | US-01–04 | 01–03 |

## Scope boundaries

| ID | Boundary | Reason |
| --- | --- | --- |
| X-01 | No new file-to-flight association, editing, flight inference, storage format or report accounting changes. | A saved item belongs to a date. A flight can span dates and a date can have several flights. |
| X-02 | Avoid global windows, scene singletons and per-cell popovers. No need to span separately presented windows or sheets. | The caller chooses the layer. A card must survive crossing cell boundaries and leave other scenes alone. |
| X-03 | No persistent inspection selection, automatic scrolling at drag edges, month scrubbing or redesign of Timeline or Settings is required. | Inspection is local to the visible calendar. Existing zoom and scroll preferences remain authoritative. |

## Discovery and shared decisions

The requested surface looks like a tooltip but contains controls.
It stays interactive until dismissed or replaced.
Use a close control, accessibility escape and an outside tap.
An outside tap on another date retargets in one gesture.
Ordinary calendar scrolling dismisses the card.
Scrolling a long card keeps it open.
The calendar and visible Locations cards continue to update behind either tooltip.
Do not place a transparent intercepting sheet over the calendar.

On attachment activation, dismiss the tooltip and present the date’s items from the calendar.
If an item moved to another day before its file loads, explain that it is unavailable for this date.
Closing the viewer leaves the same zoom and scroll position.
A new visit starts with no tooltip.
These dismissal and return details are proposed defaults, as is showing an explanatory summary for unavailable months.
[Plan 03](03-month-ranges.md) preserves feedback when expansion is unavailable.

## Research and evidence

Initial source inspection at `03ead0466` established the following constraints. The December 14 revision checked the affected paths against `0bf7d8a5a`.

| Current owner | Consequence |
| --- | --- |
| [YearView](../../Where/WhereUI/Sources/Year/YearView.swift) and [LocationsDetailContent](../../Where/WhereUI/Sources/Primary/LocationsDetailContent.swift) share [CalendarContentView](../../Where/WhereUI/Sources/Primary/CalendarContentView.swift) beneath [MainTabs](../../Where/WhereUI/Sources/MainTabs.swift). | Put the host above both navigation paths. A local cell overlay can be clipped by the scroll view even with a higher stacking order. |
| [CalendarScrollView](../../Where/WhereUI/Sources/Primary/CalendarScrollView.swift) measures tiles for pinch and animated zoom. [CalendarZoomFrames](../../Where/WhereUI/Sources/Primary/CalendarZoomFrames.swift) explicitly corrects for scrolling. | Keep transient inspection geometry separate. Test an actual moving source under the tab and navigation hierarchy before relying on geometry propagation. |
| [MonthGridView](../../Where/WhereUI/Sources/Primary/MonthGridView.swift) filters planning and combines each month into one spoken summary. [CalendarOverviewMonthButton](../../Where/WhereUI/Sources/Primary/CalendarOverviewMonthButton.swift) expands immediately. | Share the displayed day facts, provide a non-drag path and change the activation hint and hosted zoom tests together. |
| [YearReportModel](../../Where/WhereUI/Sources/Model/YearReportModel.swift) supplies badge sets. [EvidenceReader](../../Where/WhereCore/Sources/Evidence/EvidenceReader.swift) already reads metadata to form its set. [FlightAssessment](../../Where/WhereCore/Sources/DataResolution/Flights/FlightAssessment.swift) can contain gaps. | Retain grouped metadata from that read. Build details from supported flight days. Two different sets of items can mark the very same dates. |
| [BroadwayUI](../../Shared/Broadway/BroadwayUI/README.md) already supplies scoped SwiftUI infrastructure to Where. [AdaptivePaneGeometry](../../Where/WhereUI/Sources/Shared/AdaptivePaneGeometry.swift) knows Where's reserved regions. | Keep generic presentation in BroadwayUI. Inject app-specific placement bounds and style from Where. |
| [WhereStylesheet](../../Where/WhereUI/Sources/Shared/WhereStylesheet.swift) resolves Reduce Transparency independently of Reduce Motion. The [Flat theme contract](../../Where/WhereUI/Sources/Shared/AGENTS.md) excludes glass. | Resolve the tooltip fill in Where and pass it to Broadway. Keep Flat opaque and preserve motion preferences under either tint. |
| [EvidenceDetailModel](../../Where/WhereUI/Sources/Model/EvidenceDetailModel.swift) loads a file by ID. [SwiftDataStore](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) can return no bytes for either a missing record or a present note. | Read the record and optional bytes together with the existing snapshot boundary. Verify its date before reading bytes. A later change still requires revalidation. |
| [CalendarDetailMonths](../../Where/WhereUI/Sources/Primary/CalendarDetailMonths.swift) registers month and estimate scroll targets. [CalendarZoomTransitionState](../../Where/WhereUI/Sources/Primary/CalendarZoomTransitionState.swift) completes both movement and a fallback fade. | Use the measured day to align the existing month target. Restore focus after zoom completion whenever a phase started. |

Repository source and the user’s choices were sufficient for planning.
Cross-container coordinates, recognizer precedence, animation feel and spoken focus need mounted verification on the repository toolchain.

## Execution order and planning horizon

| Order | Deliverable | Why here |
| --- | --- | --- |
| 1 | [Broadway tooltip container](01-tooltip-container.md) | Exercise clipping, movement and controls with a small hosted fixture before coupling them to calendar gestures. |
| 2 | [Day inspection and attachments](02-day-inspection.md) | Ship a usable day flow and one source of date facts and actions for both scales. |
| 3 | [Month ranges and zoom](03-month-ranges.md) | Group those same facts, then change the existing tap action and its navigation tests together. |

All three plans are detailed because the interaction, grouping and ownership choices are settled.
Each deliverable has its own acceptance checks.
Revisit the next plan after the preceding checks, particularly the host geometry in 01 and the day projection and return path in 02.

## Questions and resolutions

Q-01 through Q-06 came from the user's December 4, 2026 replies. Q-07 came from the December 14 review response.
Q-01 through Q-05 settled the initial design. Q-06 revises the background after comparing glass with the original fill.
Closure reflects the consistency review below.

| ID | Status | Decision and integration | Blocking impact |
| --- | --- | --- | --- |
| Q-01 | closed | Ordinary swipes scroll. Tap directly or hold briefly, drag freely and lift to pin. [Day gestures](02-day-inspection.md#touch-and-accessibility), R-03. | Resolved for 02 |
| Q-02 | closed | Keep direct zoom reachable through **Show month** alongside pinch and toolbar. [Month activation](03-month-ranges.md#activation-and-zoom), R-06. | Resolved for 03 |
| Q-03 | closed | Group consecutive equivalent days across the entire month, including empty spans. Break out event dates. [Range rules](03-month-ranges.md#range-rules), R-05. | Resolved for 03 |
| Q-04 | closed | Open saved items by day, including notes, separately from flight details. The December 14 reply confirms [checking the date at detail load](02-day-inspection.md#check-the-date-when-opening-an-item) even when the list is stale. R-04 and X-01. | Resolved for 02 and 03 |
| Q-05 | closed | Share the API across apps in BroadwayUI. Where supplies calendar content and styling. [Host contract](01-tooltip-container.md#host-contract), R-01 and R-02. | Resolved for 01–03 |
| Q-06 | closed | The user chose 10% and 80% on the preview's glass tint opacity scale. This replaces the solid Standard fill for both zoom levels. See [shared rendering](01-tooltip-container.md#4-draw-and-animate-one-shape), [Where styling](02-day-inspection.md#install-and-style-the-host) and [month checks](03-month-ranges.md#acceptance-and-verification), R-02 and R-07. | Resolved for 01–03 |
| Q-07 | closed | Day and month tooltips cover only part of the screen. Keep the visible UI updating behind them. [Presentation](#discovery-and-shared-decisions), R-07. | Resolved for 01–03 |

## Plan review

On December 4, 2026, the author and an independent reviewer checked the full series and illustration against `03ead0466`, both answer rounds, existing callers, date semantics and zoom tests.
All three plans have executable checks and an acyclic dependency order.
No open product question blocks execution.

Review found that dismissing on every scroll could interrupt VoiceOver while it reveals another date.
Plan 02 now distinguishes user scrolling from a pending accessible reveal.
Plan 03 covers focus when zoom has no moving overlay, keeps the existing spoken stay grouping and updates both direct month activations and the shared test helper.
Rechecked those paths against the calendar source and hosted tests.

The December 4 revision review checked all three plans against the theme and accessibility owners at `03ead0466`, unchanged on main through `d74bcefe5`.
The original solid illustration remains a layout reference. The new matched comparison shows the revised tint decision.
Broadway accepts the fill, Where resolves it and both calendar scales verify it. The revision keeps Reduce Motion independent and checks changes while a card is open.

### December 14, 2026 revision

Two independent reviewers checked the overview, three plans and both illustrations. This review supersedes the earlier checks for the revised paths.
The readability pass led to clearer examples of retargeting, month activation and which facts a region filter hides. The reader rechecked those passages and the shared date example.

The technical pass against `0bf7d8a5a` checked target clipping, row visibility, zoom focus with and without a transition, and overlapping plans.
It also found that a device time zone could change the displayed date even after a correct record lookup.
The reviewer rechecked the revised date handling across grouping, detail reads, labels and VoiceOver.
Plan 02 uses the existing store snapshot contract and specifies tests for changes during a read. The storage protocol stays unchanged.

The user declined pausing updates behind partial overlays. [Q-07](#questions-and-resolutions) applies to both tooltips.
The separate attachment viewer opens after dismissal and retains existing sheet presentation rules.

The examples above record the design review. The implementation evidence below supersedes their proposed behavior where noted.

## Review and delivery

The implementation is on the [same PR](https://github.com/kyleve/Stuff/pull/656). Start with the [rendered day and month](../../Where/WhereUI/SnapshotTests/__Snapshots__/CalendarInspectionSnapshotTests) and [theme comparisons](../../Where/WhereUI/SnapshotTests/__Snapshots__/CalendarTooltipSnapshotTests/themes). The screenshots use synthetic data. They show layout and appearance, while mounted tests cover navigation, dismissal, live availability and saved-item validation.

- [01](01-tooltip-container.md#recovery-and-progress) records the host boundary, geometry and dismissal checks.
- [02](02-day-inspection.md#recovery-and-progress) records day inspection, refresh and attachment validation.
- [03](03-month-ranges.md#recovery-and-progress) records zoom, range and integration checks, including the Reduce Motion fix.

Keep STU-365 in review through merge and reconcile the remaining hardware checks before closure.
