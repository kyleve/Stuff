# Make calendar snapshots easier to review and remove RTL image cases

In the sample report, the traveler spends 28 days of May in California and the last three in New York. When someone focuses on California, the three New York dots should disappear and both totals should stay visible. Checking that small difference used to mean finding May in two screenshots of an entire year.

Now a reviewer can compare [May](../../Where/WhereUI/SnapshotTests/__Snapshots__/CalendarContentViewSnapshotTests/calendarContent.WithData_iPhone.png) directly with [May focused on California](../../Where/WhereUI/SnapshotTests/__Snapshots__/CalendarContentViewSnapshotTests/calendarContent.Focused_iPhone.png). The first phone image shrank from 9,792 to 1,438 pixels tall at the same 1,206-pixel width. Its original survives as [FullYear](../../Where/WhereUI/SnapshotTests/__Snapshots__/CalendarContentViewSnapshotTests/calendarContent.FullYear_iPhone.png), where a reviewer can still check how the months fit together.

## Planning checkpoint

The owner requested smaller calendar images, a few full-height checks and removal of right-to-left (RTL) snapshots from the suite and defaults. Both steps are complete. [PR #521](https://github.com/kyleve/Stuff/pull/521) merged as `a76094de5` on November 17, 2026. Nothing remains to implement here. [STU-121](https://linear.app/kve/issue/STU-121) covers the broader snapshot performance work.

The December 2 review checked the merge against the providers, tests and reference files at `e7f6b738b`. The timings and test results below belong to the November runs.

## Execution order

1. [Remove six RTL image cases](01-remove-rtl.md). Running the unchanged calendar suites alongside the affected screens gave the next step a baseline.
2. [Choose the month that shows each behavior](02-calendar-months.md). The two calendar suites gained three captures overall while drawing **60.4% fewer pixels**.

## Requirements and scope

**US-01.** A reviewer should be able to see a change to a calendar day or monthly total without searching through repeated months.

| ID | What the owner needed | Step |
| --- | --- | --- |
| R-01 | Remove all RTL image cases and references. Keep RTL out of the default capture and export selections. | 01 |
| R-02 | Show one complete month for most detail cases. Keep full calendars at two widths and check the surrounding Year screen. | 02 |
| R-03 | Keep examples of gaps, flights, evidence, region focus, plans and today's date. Preserve themes, accessibility and the separate year overview layout. | 02 |
| R-04 | Account for every reference, record only deliberate changes, inspect the new images and assert again with recording disabled. | Both |

**X-01.** Leave production direction handling and explicit layout-direction APIs intact. Keep the existing pixel comparisons and waits for the final drawing in this change.

**X-02.** Use the same report data and month renderer as the app. Avoid cropping screenshots or adding a special layout to the production calendar.

## Questions and evidence

**Q-01. Did removing RTL images require changing shared defaults?** Closed for R-01. On November 17 the inventory traced all six images to explicit choices in three Where screens. The shared presets already omitted RTL and Flyover already exported light and dark phone images by default. Plan 01 could remove those choices and document the defaults while preserving opt-in support.

**Q-02. What would a single month miss?** Closed for R-02 and R-03. The November 17 fixture review found that October shows a flexible arrival, but only November shows the overlapping stay. Plan 02 added a second month for that case. Whole screens still check scrolling content, the narrow history pane and the overview's change to one column at large text sizes. Ordinary Calendar previews and Flyover still open full scenarios.

## Plan review

The [original verification notes](https://github.com/kyleve/Stuff/tree/e7f6b738b03000bbdce0b38473bdf13a990708da/Plans/2026-11-17-snapshot-reviewability) include the exact test selections used to review the smaller Calendar images.

At `b0dfa58cb`, some detail images reached 17,510 pixels and the Year screen reached 18,102 at the largest accessibility text size (AX5). The first step could proceed independently. The second stayed an outline until review at `fdb86b6bd` identified the [months to keep](02-calendar-months.md#selected-coverage), the full screens needed alongside them and the shared production initializer. Independent review then checked the source, images and raw results. No finding remained.

The branch `test/snapshot-reviewability` followed [PR #520](https://github.com/kyleve/Stuff/pull/520) in [stack #522](https://github.com/kyleve/Stuff/stack/522). The final PR revision `fa99bfcfd`, the earlier publication `ab2465a8a` and the merge have identical trees. The final [GitHub checks](https://github.com/kyleve/Stuff/actions/runs/44130432366) and [CircleCI workflow](https://app.circleci.com/workflow/031e6cf4-f35e-4475-a4ff-7b2355ef998b) passed.
