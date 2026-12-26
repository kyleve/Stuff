# 02 — Skip pixel settling for synchronous measurement

- Status: complete
- Depends on: None. [Plan 01](01-webkit-readiness.md) ran first because the two checks shared a simulator.
- Shared scope: [US-01, requirements and exclusions](README.md#what-counted-as-an-improvement)

## Summary

Waiting for every pixel to settle before measuring height delayed captures whose layout was already fixed.

1. **Measure three fixtures immediately.** The full calendar still waits because more rows can appear.
2. **Wait for artwork before taking the final picture.** A region card can reach its final height while its map is missing.

## How sizing differs from drawing

The runner asks two different questions about a full-content snapshot. How tall must the image be to fit everything? Has the view finished drawing at that size? A map can arrive late and change the answer to the second question while leaving the first answer intact.

On November 16 we traced what each candidate could still change after appearing. For Q-01, we allowed immediate measurement only when the fixture already supplied everything that determined height. A change in size, panel membership or rendered content would rule that fixture out.

## Why three fixtures qualified

**Region summary cards.** Text and style determine the height. Outlines appear in backgrounds and a stamp with a fixed frame. Those paths can change the picture without moving a line of text. We moved the three path requests from `onReadyToMeasure` to `prepareForCapture`. The final picture still waits for the artwork.

**Flight day reviews.** A task runs when the view appears, so checking for the presence of a task alone would have excluded this case. The fixture already supplies the review and its report has no later scan result. The mounted task calls [`receive(nil)`](https://github.com/kyleve/Stuff/blob/0312c629439cc4e6f3cf8ab31bdf344078b63b7d/Where/WhereUI/Sources/Resolution/FlightReviewModel.swift#L84), which leaves the review alone. This reasoning depends on the seeded report.

**The standalone accessible month.** The `MonthAccessibility` case gives `MonthGridView` a complete month with no loading task. The full calendar could load more rows after appearing. Measuring it too early could cut off the bottom of the screen, so it kept its original wait in this change.

[PR #512](https://github.com/kyleve/Stuff/pull/512) set `measurementReadiness: .immediate` on these three groups. The existing sizing pass still found the full height. Final settling, navigation, accessibility parsing and configurations stayed the same.

## How much measurement time changed

| Suite, in seconds | #511 full run | Focused run | Saved |
| --- | ---: | ---: | ---: |
| RegionSummaryCard | 16.549 | 0.533 | 16.016 |
| FlightDayDetailView | 11.116 | 1.624 | 9.492 |
| CalendarContentView | 32.906 | 31.713 | 1.193 |
| Total intrinsic measurement | 60.571 | 33.870 | 26.701 |

The calendar row includes the unchanged full calendar, which explains the smaller saving. The focused run included extra image review work, so this table compares only measurement time. All three tests and 155 captures passed without retries. Identities and pixel counts matched the parent. The [matched full runs](README.md#outcome) checked final sizing, tiles and unchanged references across the suite.

```sh
./test --no-generate --skip-host-tests \
  --only WhereUISnapshotTests/RegionSummaryCardSnapshotTests \
  --only WhereUISnapshotTests/FlightDayDetailViewSnapshotTests \
  --only WhereUISnapshotTests/CalendarContentViewSnapshotTests \
  --timings --review --record never
```

## Which decisions still apply

This step is complete. At `e7f6b738b`, [RegionSummaryCard](../../Where/WhereUI/Sources/Primary/RegionSummaryCard.swift), [FlightDayDetailView](../../Where/WhereUI/Sources/Resolution/FlightDayDetailView.swift) and [MonthAccessibility](../../Where/WhereUI/Sources/Primary/CalendarContentView.swift) still request immediate measurement. Recheck those choices if artwork starts affecting layout or a fixture can publish new content after it appears.

Calendar coverage evolved separately. [PR #518](https://github.com/kyleve/Stuff/pull/518) taught the full calendar to signal when the mounted layout is ready. The [retry test](../../Where/WhereUI/SnapshotTests/CalendarContentViewSnapshotTests.swift) checks that a new mount waits for its own presentation. [PR #521](https://github.com/kyleve/Stuff/pull/521) focused several scenarios on individual months. [CalendarSnapshotCases](../../Where/WhereUI/Sources/Primary/CalendarSnapshotCases.swift) shows where a full screen still needs that signal.

Later changes in [#535](https://github.com/kyleve/Stuff/pull/535) and [#541](https://github.com/kyleve/Stuff/pull/541) also let selected cases draw immediately or reuse the measured view. For example, the standalone month now opts into immediate final capture in the image suite. The original 26.701-second saving predates those changes.
