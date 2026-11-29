# 01 — Separate Alerts and Data resolution

- Status: ready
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

- [ ] Move routes, controls and copy.
- [ ] Verify search, runtime navigation and rendered screens.
- [ ] Review and publish the implementation.

November 29 decision from the owner’s request: Data resolution and Find issues share a page below Alerts. Execution has not started. After an execution request, begin with the destination and its focused search tests.
