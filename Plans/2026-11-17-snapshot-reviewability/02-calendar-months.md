# Show the month that explains each calendar change

Status: complete

Dependencies: none in production. [Plan 01](01-remove-rtl.md) ran first so the comparison could use the unchanged calendar images.

Scope: [US-01, R-02 through R-04, X-01 and X-02](README.md#requirements-and-scope).

## Summary

A small change to one travel day was hard to find in a full year of calendar images.

1. **Show the relevant month with its footer.** The flexible itinerary gets separate October and November views to expose the overlap.
2. **Keep full-screen checks for scrolling, initial position and year layout.**

## Why the itinerary needs two months

The itinerary fixture explains why the team chose months individually. A traveler can arrive in New York between October 15 and 17. Their departure can slip into November, when a California stay begins. October shows how the calendar draws a flexible arrival. A reviewer looking only at October would miss an error in the overlap. The suite now shows both months separately in light and dark mode.

## Selected coverage

The [case declarations](../../Where/WhereUI/Sources/Primary/CalendarContentView.swift) pick dates from the [sample reports](../../Where/WhereUI/Sources/Preview/PreviewSupport.swift). Each image includes the whole month, down to its footer.

| Case | Month | What to look for |
| --- | --- | --- |
| `WithData`, `Focused` | May | The days switch from California to New York. Focusing California filters the dots while both totals remain visible. |
| `Flights` | July | Both completed flights appear in the same month. Separate day cells show the flight and evidence badges together. |
| `Itinerary` | October | Flexible dates and days at home |
| `ItineraryOverlap` | November | The two plans can cover the same days. |
| `Empty` | July | Today's highlight remains visible without recordings. |
| `FocusedPlannedStay`, `PlannedStayHidden` | July | Compare a focused New York plan with the case where planning is hidden. |
| `MultiRegionPlannedStay` | July | The fixture now plans California so the change from recorded New York days is visible. |
| `MissingDays` | January | Scattered recordings leave visible gaps. |
| `FutureWithoutPlans` | January of the next year | A whole future month has neither records nor plans. |

### Where the whole screen matters

A single month cannot catch a missing month farther down the scroll view. `FullYear` keeps the original phone calendar and `HistoryColumn` keeps the narrow pane. `InitialPosition` still shows where the phone opens. The year overview has its own layout, including a single column at AX5. It keeps the full set of overview cases, including themed plans, focus, past and empty years and hidden estimates.

[YearView](../../Where/WhereUI/Sources/Year/YearView.swift) keeps the loaded screen and the restored overview in phone light and dark. Five smaller images exercise the actual mode picker in light, dark, AX5, increased contrast and with accessibility annotations. A reviewer can check selection, vertical arrangement and labels without scanning the year underneath.

That trade removed five full-screen references. Three showed the loaded Year screen on a tablet, at AX5 or with annotations. Two showed the empty phone screen in light and dark. Empty months, the separate empty preview and the [adaptive loading, failure and empty checks](../../Where/WhereUI/SnapshotTests/YearViewSnapshotTests.swift) remain. A change to how the picker fits the rest of the screen at those sizes would warrant revisiting that choice.

## Design

A hand-built month could look plausible even if the app stopped hiding plans. Both paths now call the same [MonthGridView initializer](../../Where/WhereUI/Sources/Primary/MonthGridView.swift). It takes the report and region focus, uses the report's calendar and applies the same planning preference to daily markings and monthly summaries.

The diagram shows the detail paths as merged. It omits overview rendering and the separate badge and picker cases.

```mermaid
flowchart TD
    Model["CalendarModel builds months from the year report"]
    Model --> Screen["Existing CalendarContentView displays the year"]
    Model --> Sample["New DEBUG CalendarMonthSnapshot selects one month"]
    Screen --> Grid["Shared MonthGridView initializer"]
    Sample --> Grid
    Grid --> Draw["Production day grid and monthly footer"]
```

[CalendarSnapshotCases.detail](../../Where/WhereUI/Sources/Primary/CalendarSnapshotCases.swift) uses the same case names, traits and widths for the two paths. Ordinary Calendar previews and Flyover still show full screens. The image suite and a separate “Snapshot subjects” preview ask for the month. The frame then takes its height from the content, with the usual padding and background. This avoids both cropping and a test-only layout branch in the app.

[CalendarMonthSnapshot](../../Where/WhereUI/Sources/Primary/CalendarMonthSnapshot.swift) needs a loaded report that produces the requested month. A missing or invalid fixture fails immediately. Since the month is ready synchronously, the renderer can measure it at once. In this change it still waited for the final pixels to settle. `FullYear` and the overviews kept the [mounted calendar check](../2026-11-17-snapshot-completion-hooks/README.md) before measurement.

## Execution and acceptance

The November 17 review at `fdb86b6bd` resolved [Q-02](README.md#questions-and-evidence) after checking the dates and the two widths. The team tested `2359e93e0` and published the change in [PR #521](https://github.com/kyleve/Stuff/pull/521).

1. **Compare before recording.** The first run reported 28 resized images and eight new names, exactly the intended changes. Two new images showed the November overlap, five showed the picker and one kept the full year.
2. **Preserve the original year.** The team reused the old phone `WithData` PNG for `FullYear`. Its 1,206 × 9,792 pixels and SHA-256 (`781646e6be160eeb218c96196b5dbf13a8b5ac18a8e0544b18cc0f2f63c86b58`) still match the original. The recording run wrote the 28 smaller images and seven new component images. The team removed the five retired YearView references.
3. **Inspect every changed subject.** Review covered light and dark, tablet, AX5, contrast and annotations. The months showed the expected badges, gaps, dots, plans, totals and current day. Reviewers found no blank or clipped frames. An independent reviewer checked the images, the original year bytes, source and raw results back to `b0dfa58cb`.
4. **Assert with recording disabled.** The final run passed 25 unit test functions in six suites and eight image test functions in five suites. All 162 captures passed without retries. The forced retry regression also passed. It deliberately remounts a calendar to check that the new instance is ready.

The PR shows the [July flight month](https://github.com/kyleve/Stuff/pull/521#discussion_r4602721804) and the [AX5 picker](https://github.com/kyleve/Stuff/pull/521#discussion_r4602722083). The published markup included image tags and alt text. Both the public PNGs and GitHub's proxy copies matched the reviewed files. Browser access was unavailable to check how the comments laid out.

## Execution evidence

Only the two calendar suites are in this comparison. A theme sheet stores multiple panels in one PNG, and each panel has a timing row. That accounts for the two extra captures in each column.

| November measurement | Before | After |
| --- | ---: | ---: |
| Reference files | 73 | 76 |
| Timed captures | 75 | 78 |
| Pixels | 750,675,471 | 297,023,451 |
| Tiles | 120 | 85 |
| CalendarContentView capture time | 52.994 s | 37.614 s |
| YearView capture time | 19.958 s | 17.946 s |
| Combined capture time | 72.952 s | 55.560 s |

Of the original captures, 42 kept their dimensions, 28 shrank and five disappeared. Eight joined the suite. All 40 unchanged reference files matched their originals byte for byte. Passing the image assertions allows small pixel differences in a fresh capture. The retained cases kept their earlier diagnostics, with slight variation in the unchanged adaptive Locations case.

This workload used **60.4% fewer pixels and 29.2% fewer tiles**. The two suites took **17.392 seconds less (23.8%)** with the same timing and review flags. The other 84 captures varied by 0.241 seconds. This was one local debug simulator comparison on Xcode and iOS 27.2. The subjects changed, so the result cannot isolate renderer speed or predict CI wall time. The comparison excludes failed runs.

### Original checks

Both preliminary runs selected `WhereUISnapshotTests/CalendarContentViewSnapshotTests` and `WhereUISnapshotTests/YearViewSnapshotTests` with `--no-generate --timings --review`. The first used `--record never`. The second used `--no-build --record failed`. Both returned the expected exit 65 for changed or missing references. The local work directories were `/private/tmp/stuff-calendar-months-compare-20261117`, `/private/tmp/stuff-calendar-months-record-20261117` and `/private/tmp/stuff-calendar-months-review-20261117`.

```sh
TEST_WORKDIR=/private/tmp/stuff-snapshot-reviewability-final-20261117 ./test \
  --only WhereUITests/CalendarModelTests \
  --only WhereUITests/CalendarMonthAccessibilityTests \
  --only WhereUITests/CalendarContentViewTests \
  --only WhereUITests/CalendarSnapshotReadinessTests \
  --only WhereUITests/YearViewTests \
  --only WhereUITests/WhereFlyoverCatalogTests \
  --only WhereUISnapshotTests/MainTabsSnapshotTests \
  --only WhereUISnapshotTests/SettingsViewSnapshotTests \
  --only WhereUISnapshotTests/OnboardingThemeSelectionViewSnapshotTests \
  --only WhereUISnapshotTests/CalendarContentViewSnapshotTests \
  --only WhereUISnapshotTests/YearViewSnapshotTests \
  --no-generate --timings --review --record never
```

Architecture, applicable host checks, SwiftFormat, symbol lint, whitespace and tracked guidance checks passed. The guidance check excluded an unrelated untracked `simple-english` skill and restored it unchanged. Local testing covered the selected suites only and did not exercise a physical device. The [final CI checks](README.md#plan-review) passed.

## What changed afterward

At `e7f6b738b`, the same 64 CalendarContentView and 12 YearView reference paths remain. Twenty-four files have different contents, including updated annotations and overview images. [CalendarDetailMonths](../../Where/WhereUI/Sources/Primary/CalendarDetailMonths.swift) now calls the shared initializer for the scrolling detail view.

Two later changes matter when interpreting the timing table. [PR #535](../2026-11-18-settlement-clocks/README.md) allowed verified cases such as Flights to draw immediately. Months with hatched plans kept their settled policy. [PR #541](../2026-11-18-production-snapshot-capture/README.md) allowed eligible cases to reuse the view mounted for measurement. The [image test](../../Where/WhereUI/SnapshotTests/CalendarContentViewSnapshotTests.swift) selects the capture mode and still exercises retries. A new timing comparison would need a fresh baseline. This step is complete.
