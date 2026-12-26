# 01 — Separate Alerts and Data resolution

- Status: complete
- Depends on: None
- Shared context: [Overview](README.md)

## Summary

A single Settings page mixed notification preferences with tools for finding and correcting data issues.

1. **Find reminders, summaries and issue notifications in Alerts.**
2. **Open Data resolution for GPS drift tolerance and issue scans.** It sits directly below Alerts.

## Two reasons to open the old page

A person looking for **Find issues now** used to open **Alerts & Data Resolution**.
Someone who only wanted to turn off **Issue alerts** opened the same page.
Adding another notification there would make the distinction even harder to see.
This step gave each task a destination before [arrival notifications](03-arrival-notifications.md) joined Alerts.

## Where the controls went

| Task | Destination in [#624](https://github.com/kyleve/Stuff/pull/624) |
| --- | --- |
| Change daily reminders, summaries or Issue alerts | [Alerts](../../Where/WhereUI/Sources/Settings/AlertsSettingsView.swift) |
| Adjust GPS drift tolerance or scan for issues | [Data resolution](../../Where/WhereUI/Sources/Settings/DataResolutionSettingsView.swift), immediately below Alerts |
| Manage storage or review diagnostics | Data, then Privacy & Diagnostics, directly above Explore Features |

The [Settings catalog](../../Where/WhereUI/Sources/Settings/SettingsSearch.swift) already described list order, searchable rows and which groups a build or demo can show.
Registering the new page there let the [destination builder](../../Where/WhereUI/Sources/Settings/SettingsDestinationView.swift) push the same view from either entry point in [Settings](../../Where/WhereUI/Sources/Settings/SettingsView.swift).
Search also passes the row to focus.
The change preserved the visibility rules for App Updates and demo data, and the position of About.

Explore Features links and Flyover now lead to the same pages.
This delivered US-03 and the navigation part of [R-05 and R-06](README.md#requirements) under [X-03](README.md#scope-boundaries).
See the [Settings contracts](../../Where/WhereUI/Sources/Settings/AGENTS.md) for routing and the [UI guidance](../../.agents/skills/building-ui/SKILL.md) for snapshots.

## Why the scan result moved with the button

Suppose a scan reports three issues and the traveler then changes the drift threshold.
Leaving “three” on screen would imply the new threshold produced that count.
A slow scan could even put the old result back after it had disappeared.

[FindIssuesSection](../../Where/WhereUI/Sources/Settings/FindIssuesSection.swift) keeps the year and threshold with each request.
Changing either clears the displayed result.
Only the matching request can finish the local progress indicator and show a count or failure.
The button stays disabled while that scan runs.
The shared report still refreshes the Resolve badge if the traveler leaves Settings.

[PR #636](https://github.com/kyleve/Stuff/pull/636) later put **Flight banner duration** between the threshold and the scan.
At `e7f6b738b` the page has all three controls.
Banner duration has no bearing on which issues the scan finds.

## Acceptance and verification

The November 29 checks ran on iPhone 17 with iOS 27.2.
Independent review checked both routes and their callers.
Branch commit `6fe97c6b2` included 36 new or updated image references.

| Check | Recorded result |
| --- | --- |
| Focused `./test --only` runs | 27 tests passed across Settings search, Alerts, Data resolution, Flyover and the Insights & Accuracy guide. [Search tests](../../Where/WhereUI/Tests/SettingsSearchTests.swift) check ordering, visibility and focus. |
| Mounted navigation and scan | Tests opened the new page and Issue alerts. The [scan test](../../Where/WhereUI/Tests/DataResolutionSettingsViewTests.swift) matched the badge and checked that changing the threshold removed the result. It reads the current VoiceOver hierarchy because a recycled form cell can retain old text. |
| Snapshots with `--record never --review` | Six tests compared 85 images across Alerts, Data resolution, Settings, Insights & Accuracy and MainTabs. Review covered both themes, large type and adaptive layouts. |
| Catalog and host checks | `./xcstrings --lint` passed all nine catalogs. SF Symbols, host checks and architecture enforcement also passed. |

One adaptive MainTabs capture at accessibility size AX5 still showed the old title near the bottom.
The difference fit within the image tolerance.
Visual review caught it, and all 59 MainTabs captures passed after refreshing that reference.

The [merged PR](https://github.com/kyleve/Stuff/pull/624) also made the accessibility captures use the app's destination registration.
That exposed 13 guide links as buttons.
The [combined verification record](03-arrival-notifications.md#what-the-merged-pr-verified) includes those later checks.
No navigation work remains in this step.
