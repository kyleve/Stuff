# 03 — Snapshot phase two and remaining candidates

- Status: complete
- Depends on: [02 — Snapshot phase one](02-snapshot-phase-one.md)
- [Requirements and exclusions](README.md#outcome-and-requirements) cover R-04, R-05, X-01 and X-02.

## Summary

Repeating every phone variant on iPad made nine suites expensive to review.

1. **Keep five phone variants and a light iPad example for each selected case.** A tablet-only accessibility failure can escape this combination.
2. **Keep the flight review row visible on its own.** Its parent normally hides the points.

## Which tablet failures can slip through?

For eight screens, the same example appeared five ways on a phone and five ways on an iPad.
The question was how often wider layout could interact with a change in appearance or accessibility.
The review kept a light iPad image to catch layout changes and all five phone images to catch changes in light mode, dark mode, large text (AX5), increased contrast and accessibility annotations.

That leaves a real gap. A label that clips *only* on iPad at AX5 could pass all six checks.
The review accepted that risk for these examples and kept every additional named state.
A demonstrated tablet-specific failure would be a reason to restore the affected combination.

## Why the second pass grew from 32 to 36 images

The eight proposed cases each lost four iPad variants. On the original branch that would have brought the total from 925 to 893 PNGs.

| Screen suite | Example | All references before | After |
| --- | --- | ---: | ---: |
| AboutSettingsView | Default | 16 | 12 |
| DataSettingsView | Default | 10 | 6 |
| DevicesSettingsView | Default | 12 | 8 |
| LicenseView | Default | 12 | 8 |
| RegionsSettingsView | Overview | 10 | 6 |
| DayRelabelView | Default | 12 | 8 |
| ManualDayView | Add | 16 | 12 |
| LoggedDaysView | Loaded | 14 | 10 |

The [flight review point row](../../Where/WhereUI/Sources/Resolution/FlightReviewPointRow.swift) needed a separate decision.
Its parent starts with the points disclosure collapsed, so even a full tablet image of the parent can hide a broken row.
The review kept the row inside its production-style Form at the existing full-content width.
That preserved a visible tablet example without reframing or recording new images.

The same six configurations then worked for the row's `Gap` example.
`Restore` and `Ground` each kept light and dark phone images.
The suite went from 14 to 10 references. Those four additional deletions brought the original branch to **889 PNGs**.
The [merge accounting](README.md#delivered-result) explains why the published total was 893.

## Which other tests earned their place

**Periscope viewer.** Two tests checked only whether a window appeared.
One injected comfortable density and neither verified what the user saw or whether content loaded.
The viewer's light and dark snapshots already exercised its public root.
Model and stylesheet suites covered queries, persistence and density.
The change deleted `PeriscopeViewerHostingTests` and its private defaults helper, bringing the series to 57 fewer unit declarations.

**Other Periscope tools.** The review could not find equivalent images for every tool.
It retained 18 mounting checks across nine files. These checks give no assurance that asynchronous loading finished or that a view switched stores.
[STU-49](https://linear.app/kve/issue/STU-49) recorded the partial cleanup and retired the request to convert every check to a snapshot.
The historical migration manifest stayed intact.

**Planned stays.** In the [editor](../../Where/WhereUI/Sources/Forecasting/PlannedStayEditor.swift), flexible arrival and departure add date controls and accessibility labels.
`NewStay` and `FlexibleStay` therefore kept separate sets of representative images.
The overlap and deleted-while-editing examples also remained.

**Alerts and Visible Year.** Neither screen had its own image suite at the time, so both mounting tests stayed.
That reason expired when [#624](https://github.com/kyleve/Stuff/pull/624) added [Alerts](../../Where/WhereUI/SnapshotTests/AlertsSettingsViewSnapshotTests.swift) and [Visible Year](../../Where/WhereUI/SnapshotTests/VisibleYearSettingsViewSnapshotTests.swift) images.
At `e7f6b738b`, [Alerts tests](../../Where/WhereUI/Tests/AlertsSettingsViewTests.swift) check disabled controls, saved choices and search routing.
The [Visible Year test](../../Where/WhereUI/Tests/VisibleYearSettingsViewTests.swift) still checks only that the host has a view.

## Progress and evidence

Branch commit `6f2bc86e9` completed this step in [#505](https://github.com/kyleve/Stuff/pull/505).
Independent review against `d36763ed8` accounted for all 36 deletions and verified unchanged hashes for the 80 surviving WhereUI images in these nine suites.
It found no actionable code issue.

The original `./test --record never --timings` run used repeated `--only` selections.

| Selection | Passed |
| --- | --- |
| `PeriscopeToolsTests` suites PeriscopeViewerModelTests, PeriscopeStylesheetTests and PeriscopeStylesheetEnvironmentTests | 23 unit tests |
| `WhereUISnapshotTests` for the eight screens above and FlightReviewPointRow | 80 references |
| `PeriscopeToolsSnapshotTests/PeriscopeViewerSnapshotTests` | 2 references |

The timing identities matched all 82 surviving images in those ten suites. No image was recorded or modified.
The temporary log was `/private/tmp/stuff-test-reduction-phase-two.log`, with full output and timings alongside it.
Swift formatting, whitespace, guidance and the 71-suite shard inventory checks passed.

## Resume point

Complete. The [integration record](README.md#main-integration--2026-11-15) covers the later branch fixes, merge and limits of verification.
The [separate findings](README.md#related-work-and-delivery) include Manual Day range coverage, which this step left unchanged.
