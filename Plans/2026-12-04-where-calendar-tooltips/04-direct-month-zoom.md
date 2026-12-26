# 04 — Tap a month to zoom in

- Status: complete
- Depends on [03 — Month ranges and zoom](03-month-ranges.md), including [02 — Day inspection](02-day-inspection.md).
- [Decisions Q-02 and Q-03](README.md#questions-and-resolutions) · [PR #656](https://github.com/kyleve/Stuff/pull/656)

## Summary

The month card added an extra tap between the year overview and the detailed calendar.

1. **Zoom straight to the tapped month.** Day inspection and attachments stay available in the detailed calendar.
2. **Signal an unavailable month with a shake or pulse and a VoiceOver announcement.**

## What changed after phase 03

The month card in 03 added a second tap to reach the calendar and grouped every date just to show that intermediate view.
Remove that step and keep the day interactions. This revises [R-05 and R-06](README.md#requirements) for US-02 and US-03 while preserving R-01–04, R-07 and [X-01–03](README.md#scope-boundaries).

## One activation path

Route [the tile](../../Where/WhereUI/Sources/Primary/CalendarOverviewMonthButton.swift) to [the existing zoom action](../../Where/WhereUI/Sources/Primary/CalendarContentView.swift) with its own month target.
[CalendarPresentationState.expand](../../Where/WhereUI/Sources/Primary/CalendarPresentationState.swift) checks current availability, including planning changes. Keep unavailable tiles actionable for rejection feedback.
Preserve the spoken month summary and restore the hint for the available or unavailable state.

Use a single calendar day for inspection. Remove the month card, **Show month**, range grouping and their dedicated copy, fixtures and tests.
Keep day facts, date-scoped attachment validation and the existing calendar and Timeline summaries.
Keep the [zoom focus recovery](03-month-ranges.md#accessibility-and-guidance) for late layout and Reduce Motion. The change introduces no new coordination or persisted state.

## Acceptance and verification

Use [the test runner](../../.agents/skills/running-tests/SKILL.md) with `./test --only` for the affected WhereUI suites.

- In `CalendarContentViewTests`, activate a month once and verify the chosen month reaches detail. Exercise an unavailable month before and after planning changes. Check repeated zoom, saved position, resize and the separate estimate destination.
- Keep the month accessibility and zoom tests for spoken summaries, reduced motion, focus after layout and interruption. A cancelled zoom must leave the next screen's focus alone.
- Verify day selection, dragging, dismissal and attachment actions. Run the overview and day snapshot cases with `--record never`. Check the restored overview hints and the retained Standard and Flat day cards. The month-card captures from 03 no longer apply.

## Recovery and progress

If a tap lands on the previously restored month, trace the tile target through expansion and the live detail scroll position. Check the existing layout retry before changing restoration.

On December 14, 2026, [PR #656](https://github.com/kyleve/Stuff/pull/656) restored direct activation after `67b57b4b2`. The inspection target now holds a single `CalendarDay`. The month card, its date grouping and six related images were removed. The two overview accessibility references match `main`.

On iPhone 17 with iOS 27.2, `./test --only` passed 87 tests across the ten WhereUI calendar suites, both stylesheet and theme suites, YearViewTests and both LocationsView suites. The July activation reached detail without selecting a day. The test then opened **Inspect days** and moved to the next date. August stayed in the overview until planning made it available. Repeated activation and zoom passed with and without Reduce Motion at 402 and 1210 points.

Seven tests in the four calendar snapshot suites and MainTabsSnapshotTests passed with `--record never`, including the unchanged day comparisons for both themes. Architecture, SwiftFormat, SF Symbols, string catalogs, snapshot shard validation and diff checks passed. Independent review confirmed the overview behavior and identified a wording correction for the unavailable-month announcement.

**Handoff.** The change is ready for review. Physical touch gestures and live VoiceOver announcements still require device verification.
