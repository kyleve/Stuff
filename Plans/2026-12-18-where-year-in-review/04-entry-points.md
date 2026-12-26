# 04 — Invite people in January and keep every year in Settings

- Status: outline
- Depends on: [01 — Year facts](01-year-facts.md), [02 — Viewer](02-review.md), [03 — Progress](03-progress.md)
- Shared context: [Overview](README.md)

## Intended outcome

On January 1 someone can enjoy last year's review before recording their first day of the new year. They can stop, continue on another device, dismiss the card or finish. Settings → Report year keeps every eligible review accessible without changing the year shown in other tabs.

## Review focus

- [Rollover](#one-year-at-a-time) What happens to an unfinished invitation when a new review arrives? The new year might still have no Locations cards.

## One year at a time

Use local Gregorian dates in the same calendar as the report. In this example 2025 and 2026 have recorded history. The person leaves the app on a different report year.

| When | Top of Locations | Year in Review below the Report year selector |
| --- | --- | --- |
| November 30, 2026 | 2025 if still unfinished and visible | 2025 and earlier eligible years |
| December 1–31, 2026 | Same 2025 invitation | 2026 so far through today, then past years |
| January 1, 2027 | 2026, including before the first 2027 fix | 2026 from the beginning, then Continue 2025 if unfinished and earlier years |
| After closing midway | Continue 2026 | Same list, also available after dismissal |
| After Done or dismissing the invitation | No card for 2026 | 2026 still opens and can be replayed |

On January 1, 2027 the 2026 review replaces 2025's invitation. Someone midway through 2025 can Continue from their furthest chapter in Settings. Only the newly completed year gets a slot on Locations, even if the previous invitation was never dismissed. [Q-08](README.md#q-08) records this choice. A year with no recorded presence gets no invitation. A later import can make it eligible. Completing the December preview leaves the January invitation untouched.

## Known design and assumptions

[LocationsScreen](../../Apple/Apps/Where/WhereUI/Sources/Primary/LocationsScreen.swift) splits empty, initial loading and failure surfaces from [populated cards](../../Apple/Apps/Where/WhereUI/Sources/Primary/LocationsCardsView.swift). Put one compact, year-labelled invitation first on both paths. Keep alignment at the top when it is present. Give it a small stamp, concise invitation or Continue action and a separately labelled dismiss button. Preserve access to live flight notices, pinned Elsewhere, estimates and existing rank behavior.

[VisibleYearSettingsView](../../Apple/Apps/Where/WhereUI/Sources/Settings/VisibleYearSettingsView.swift) currently changes the scene's year. Add a separate section with newest first and a distinct “so far” label. Use 01's eligible dates. [Selectable years](../../Apple/Apps/Where/WhereUI/Sources/Model/YearReportModel.swift) can omit older records and include planned years. Include the section in [Settings search](../../Apple/Apps/Where/WhereUI/Sources/Settings/AGENTS.md). Keep the selector usable if the list is empty or fails.

Host the same full-screen viewer above changing [adaptive branches](../../Apple/Apps/Where/WhereUI/Sources/Primary/AGENTS.md) in either flow. Keep Close distinct from dismissing the card. In Settings, offer Continue from the furthest chapter reached for each unfinished review and a way to start over. A completed or dismissed year opens at the beginning for replay. An explicit Done for the promoted final year also retires its card. A Settings replay cannot erase saved Continue by merely opening. Return to the same screen, selection and meaningful focus target.

Recheck on local day or zone change, activation, history and progress updates. Obtain 01's fresh Gregorian date context on each query. Test travel across New Year with the same scene still mounted. Reject late, superseded reads. Never swap the story mid-viewing on ordinary changes. On scope retirement discard the old review and pending work. Show retry for a failed opening without consuming the invitation. If a year became empty, explain and refresh the list. Keep review cues isolated from background Location-card effects.

## Questions and learning needed

[Q-03](README.md#q-03) and [Q-06](README.md#q-06) govern interrupted viewing. Check [Q-08](README.md#q-08) by crossing January 1 with the older review still open. It should stay stable until closed. The new invitation should then appear, with the older [furthest chapter](README.md#q-07) accessible in Settings.

Evidence of success includes clock-controlled tests through the table, an older year outside the picker, late import, relaunch, an empty new year, failure and retry, account switch and two-device completion. Exercise a size change with a month open and VoiceOver focus after the originating card disappears. In a short viewport with the invitation present, verify that cards scroll behind [pinned Elsewhere](../../Apple/Apps/Where/WhereUI/Sources/Primary/LocationsElsewherePanel.swift) and the last item can scroll fully into view. Review screenshots of both entry points, both themes and large text. Record a complete device run from invitation through replay and verify that every other tab retains its year.

## Refinement trigger

- Trigger: 03 demonstrates offline writes, remote convergence and retirement. The viewer and year queries are testable together.
- Evidence needed: Real availability cost, exit and sync behavior, current Locations branches, Settings search registration and launch ownership.
- Next action: Trace both entry points through a January simulation. Expand this outline with view owners, refresh and error handling, precise test commands and delivery checks.

## Requirement references

[US-01–US-03](README.md#user-stories) require [R-01–R-03, R-07–R-09](README.md#requirements) for discovery, replay, synced Continue and accessible presentation.

## Not required and explicitly avoided

[X-01–X-04](README.md#not-required-and-explicitly-avoided) exclude extra collection, live report changes, inference and forced playback. No scheduled notification is needed for discovery.

## Decisions and revisions

2026-12-18 — The owner specified January 1, December 1 through year-end, a Settings archive and persistent Continue. The follow-up answer selected one current invitation with older progress in Settings over stacking annual invitations.

## Resume point

After 03, verify [one-card rollover](README.md#q-08) and [furthest progress](README.md#q-07) using the [date table](#one-year-at-a-time) against the actual entry paths. No implementation or verification has started.
