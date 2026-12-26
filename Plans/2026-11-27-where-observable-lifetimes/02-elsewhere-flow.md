# 02 — Elsewhere flow

- Status: superseded
- Dependencies: none
- [US-02 and US-04](README.md#user-stories) · [R-03 and R-07](README.md#requirements) · [X-02 through X-04](README.md#exclusions)

## Summary

Moving Elsewhere data into its tab would make the Settings gallery resolve the same visits and place names again.

1. **Keep one Elsewhere model per scene report.** The owner canceled the proposed move.
2. **Show the tab only when visits qualify.** Hiding it leaves the shared data available to other screens.

## Why the tab was the wrong owner

Add a visit outside the tracked regions and the Elsewhere tab appears. Remove the last such visit and the app falls back to Locations if Elsewhere was selected. It seemed reasonable to create the model only while the tab existed.

Review turned up another reader. The Locations example in the Places & Your Year gallery in Settings can show those same visits. Giving the tab its own model meant the gallery would need a second one. The owner chose to keep the visits and place names reusable across both screens. There was no measurement showing that delaying allocation justified resolving the same data twice.

## What shipped

[PR #578](https://github.com/kyleve/Stuff/pull/578) left Elsewhere ownership unchanged. At `e7f6b738b`, [YearReportModel](../../Where/WhereUI/Sources/Model/YearReportModel.swift) still creates one Elsewhere model per scene report. [MainTabs](../../Where/WhereUI/Sources/MainTabs.swift) uses visit availability to show the tab. Hiding or removing the tab does not by itself discard the report's model.

[ElsewhereView](../../Where/WhereUI/Sources/Elsewhere/ElsewhereView.swift), [RegionDaysView](../../Where/WhereUI/Sources/Elsewhere/RegionDaysView.swift) and the [gallery](../../Where/WhereUI/Sources/Settings/FeaturePreviews/PlacesYear/PlacesYearFeaturesView.swift) can each ask for a refresh. The gallery card reads the first region, day count and map points. It omits place labels, but its refresh resolves names on the same model the tab and detail use. Capture code can prepare artwork from that result before rendering.

A correction can move a map point without changing a single day count. [ElsewhereModel](../../Where/WhereUI/Sources/Elsewhere/ElsewhereModel.swift) compares the complete input and uses a request sequence to reject older results. A failed same-year refresh can keep the last good content visible for retry. Changing the selected year invalidates the old result.

Ignoring a late name protects the screen. Several callers may still be waiting for the same underlying lookup in [LocationNamer](../../Where/WhereUI/Sources/Shared/LocationNamer.swift). The decision about when those callers can cancel a shared lookup belongs to [STU-228](https://linear.app/kve/issue/STU-228/make-locationnamer-cancellation-aware).

## What the branch tried

The [withdrawn implementation](https://github.com/kyleve/Stuff/commit/41de638f08834f338f29c60072f186ab0c98402e) kept visit availability on the report. A host above the Elsewhere navigation stack gave the list and pushed detail one model and one retry action. Removing and later restoring the tab created a fresh model.

The tab can remain mounted while hidden. The host therefore tracked visibility separately, along with the selected year, complete input and retry count. Review caught an ordering risk when the year changed. The refresh task prepared the model for that year before starting a new read. Day rows also checked visibility before asking for names.

To make the gallery independent, the branch gave its Locations example a separate host. Prepared captures had to pass the very instance used to resolve the artwork into the rendered example. This worked, but made the loss of reuse clear. On November 27 the owner withdrew R-03 and adopted X-04. [`6b88da9c2`](https://github.com/kyleve/Stuff/commit/6b88da9c2892f8e5e532b0b1de5797230b5a83dd) restored the shared implementation before merge.

## Execution record

| Stage | Evidence from November 27 |
| --- | --- |
| Branch implementation | The initial Phase 1 batch passed 51 tests. A later combined run had an Elsewhere interaction failure. Both mounted tests passed on the focused rerun. Model cancellation and retry tests passed. |
| Branch captures | All seven Phase 1 snapshot tests passed with recording off, including Region Days and the gallery. No references changed. |
| After withdrawal | Review found all nine affected source and test files matched the original baseline. On iPhone 17 with iOS 27.2, 23 focused tests and five snapshot tests passed with recording off. Architecture checks passed. |

The [removed interaction test](https://github.com/kyleve/Stuff/blob/41de638f08834f338f29c60072f186ab0c98402e/Where/WhereUI/Tests/MainTabsTests.swift) added a Nevada day, opened its detail, added another day and checked that the same model updated. It then removed the tab and expected a second model when the tab returned. That last expectation belonged only to the withdrawn design.

Today's [MainTabsTests](../../Where/WhereUI/Tests/MainTabsTests.swift) check tab appearance and fallback. [ElsewhereModelTests](../../Where/WhereUI/Tests/ElsewhereModelTests.swift) cover coordinate changes, cancellation, late results, shared labels and retry. See the [Locations](../../Where/WhereUI/Sources/Primary/AGENTS.md) and [test contracts](../../Where/WhereUI/Tests/AGENTS.md) for current constraints.

## Resume point

The owner canceled this change. A future proposal would benefit from measuring both the cost of keeping the model on the report and the cost of resolving the same visits and names again.
