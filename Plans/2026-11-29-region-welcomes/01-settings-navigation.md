# 01 — Separate Alerts and Data resolution

- Status: executing
- Depends on: None
- Shared context: [Overview](README.md)

## Deliverable

Settings shows **Alerts** followed immediately by **Data resolution**. The latter owns the GPS drift threshold and **Find issues now**. **Data** and **Privacy & Diagnostics** appear together immediately above **Explore Features**. This step can ship independently.

## Requirements and boundaries

Implements [US-03, R-05 and R-06](README.md#requirements). [X-03](README.md#scope-boundaries) covers existing alerts, scan behavior and unrelated Settings rows. The welcome picker and arrival toggle belong to subsequent steps.

## Design

The existing [section order and search catalog](../../Where/WhereUI/Sources/Settings/SettingsSearch.swift) drive the root list and typed search results. The [destination builder](../../Where/WhereUI/Sources/Settings/SettingsDestinationView.swift) consumes their routes. Add one pushed destination and move the two scan sections intact from [AlertsSettingsView](../../Where/WhereUI/Sources/Settings/AlertsSettingsView.swift).

```mermaid
flowchart LR
    List["Settings list or search (existing)"] --> Route["SettingsRoute and typed focus (existing)"]
    Route --> Alerts["Alerts (renamed)"]
    Route --> Resolution["Data resolution (new page)"]
    Resolution --> Scan["Drift threshold and manual scan (existing)"]
```

```swift
// Proposed routing through the existing Settings catalog and destination switch.
case .alerts: AlertsSettingsView(/* existing notification controls and focus */)
case .dataResolution: DataResolutionSettingsView(report: report, focus: route.focus)
// Root ordering: notifications [.alerts, .dataResolution], display, storage, exploreFeatures.
```

## Steps

1. Add the destination, title, localized search items, icon and exhaustive routing. Put the destination directly after Alerts in the notifications group. Move the whole storage group above Explore Features. Preserve eligible App Updates, demo visibility and About ordering.
2. Move the drift threshold, force-scan action and scan-result state together. Preserve the progress/disabled state, selected-year and threshold invalidation, failure handling and Resolve badge refresh. Keep daily reminders, daily summaries and **Issue alerts** on Alerts. Rename the old combined title and route search terms such as “GPS” and “Find issues” to the right page and focused row.
3. Update Settings destinations in Flyover and relevant feature-guide links/copy. Update the module README. Register production snapshots for the two pushed destinations and refresh affected root and search expectations. Use the [Settings contracts](../../Where/WhereUI/Sources/Settings/AGENTS.md) and [UI guidance](../../.agents/skills/building-ui/SKILL.md).

## Acceptance and verification

Run from the repository root.

| Check | Evidence required |
| --- | --- |
| `./test --only WhereUITests/SettingsSearchTests --only WhereUITests/AlertsSettingsViewTests --only WhereUITests/WhereFlyoverCatalogTests` plus the new Data resolution suite | Each destination appears once. Alerts and Data resolution are adjacent. Both storage rows precede Explore Features. Search finds each moved control at its new destination. Builds and demo states retain their existing visibility. |
| Open Settings directly and through search in a real app session with fixture data | Open each new route and go back. Change the drift threshold, run Find issues, then change the year or threshold. Verify the result clears, the badge refreshes and Issue alerts still opens the notification control. |
| `./test WhereUISnapshotTests` and `./xcstrings --lint` | Inspect the root and both destinations at phone size and large Dynamic Type. Check titles, labels, grouping and the reachability of the scan button. |

## Recovery, progress and resume

A partially moved search item is detectable through catalog uniqueness and focus tests. Move its registration and row focus together before recording snapshots. Check outgoing feature-guide and Flyover routes before committing.

- [x] Move routes, controls, searchable rows, Flyover links and localized copy.
- [x] Verify search and runtime navigation. On November 29, 2026, 27 tests in `SettingsSearchTests`, `AlertsSettingsViewTests`, `DataResolutionSettingsViewTests`, `WhereFlyoverCatalogTests` and `InsightsAccuracyFeaturesViewTests` passed on iPhone 17, iOS 27.2. The mounted tests opened the Data resolution and Issue alerts routes, activated Find issues, compared the displayed count with the report badge, and verified the previous result disappeared after a threshold change. The result records the year and threshold that produced it. The assertion reads the current VoiceOver hierarchy so recycled Form cells cannot masquerade as visible content.
- [x] `./xcstrings --lint` verified all nine catalogs. SF Symbol lint, host checks and architecture enforcement passed. The integration uses the existing typed route and Settings section groups.
- [x] Verify 85 image references across `AlertsSettingsViewSnapshotTests`, `DataResolutionSettingsViewSnapshotTests`, `SettingsViewSnapshotTests`, `InsightsAccuracyFeaturesViewSnapshotTests` and `MainTabsSnapshotTests`. The six selected tests passed with `--record never --review`. The review identified the old combined Alerts title at the bottom of one adaptive AX5 image within its pixel tolerance. Refreshing that reference and repeating the 59 MainTabs captures passed. Thirty-six new or updated references cover the affected screens. Inspection included light, dark, large type and adaptive layouts.
- [ ] Complete the combined review and publish on [PR #624](https://github.com/kyleve/Stuff/pull/624). The Settings implementation and isolated checks are complete. Resume with the coordinating agent’s publication and verification of the combined series.
