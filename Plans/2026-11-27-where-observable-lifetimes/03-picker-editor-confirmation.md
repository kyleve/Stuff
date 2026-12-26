# 03 — Picker, editor, and confirmation

- Status: complete
- Dependencies: [01 — Settings destinations](01-settings-destinations.md)
- [US-03 and US-04](README.md#user-stories) · [R-04 through R-07](README.md#requirements) · [X-01 through X-03](README.md#exclusions)

## Summary

A search or permission prompt can linger too long, while a trip draft can disappear too soon.

1. **Start each Home search fresh.**
2. **Keep a stay draft through picker visits and folds.** Reopening the same stay starts a separate edit.
3. **Discard unanswered diagnostics prompts on exit.** An old confirmation cannot authorize a changed logging policy.

## Which choices should survive navigation?

Open Home, type a search and back out. The next visit should start with an empty field. Now imagine choosing a region inside an unfinished stay. Backing out of that picker or unfolding the device should leave the draft exactly where it was.

The owner grouped these planner changes with a similar question in Privacy & Diagnostics. How long should an unanswered confirmation remain valid?

On November 27 the team refined this plan at `41de638f0`. The Settings work had shown how to test leaving a destination and how to inject a prepared model for snapshots. Neither technique depended on the [withdrawn Elsewhere host](02-elsewhere-flow.md).

## Home starts fresh on each visit

The planner used to own and preload a region selector. Its search, loading state and last selection error could outlive the Home screen. Now the [Home destination](../../Where/WhereUI/Sources/Forecasting/PlannedStaysView.swift) creates the selector when the navigation link opens. Choosing Home still calls the scene forecast's `setHomeRegion`. The normal store update carries the saved choice back to the planner.

The [stay editor model](../../Where/WhereUI/Sources/Forecasting/PlannedStayEditorModel.swift) keeps a separate selector. Its form needs tracked regions even with the picker closed and reloads them after Manage Regions. [#632](https://github.com/kyleve/Stuff/pull/632) later gave the [selector](../../Where/WhereUI/Sources/Forecasting/PlanningRegionSelectionModel.swift) different suggestions for Home and stay destinations. The two lifetimes stayed the same.

## A sheet identifies one editing session

Opening the same saved stay twice should create two independent drafts. Folding the device while the first sheet is open should keep that draft, including any pending save. The saved stay's ID alone cannot distinguish those cases.

In `42701203e`, the [planner](../../Where/WhereUI/Sources/Forecasting/PlannedStaysModel.swift) started storing a route for the sheet. The route carries Add or Edit and a presentation ID. The sheet creates the model.

[Review](https://github.com/kyleve/Stuff/pull/578#discussion_r4724697629) made Add and Edit supply the ID explicitly in `8856bb74d`. Each opening gets a fresh value that stays fixed while the sheet is open. The merge used a UUID. [#589](https://github.com/kyleve/Stuff/pull/589) later gave it the type `PresentationID<EditorRoute>`.

[PlannedStayEditorDestination](../../Where/WhereUI/Sources/Forecasting/PlannedStayEditor.swift) creates the draft above the editor's navigation stack. The picker can push and pop, and the layout can change, without replacing the owner. The planner sheet, [direct Calendar and Locations routes](../../Where/WhereUI/Sources/Forecasting/PlannedStaysDestination.swift) and Flyover use that host. A snapshot that needs an existing overlap or a failed save can still render an already prepared draft.

## Consent applies to the policy the person saw

In a DEBUG build, turn on personal data in Privacy & Diagnostics. While the dialog is open, imagine Remote Logging is switched off and then back to its original level. Comparing only the level would let the old confirmation authorize a new policy.

`54e4a6fa7` moved the pending prompt out of the process model. The [diagnostics screen](../../Where/WhereUI/Sources/Settings/PrivacyDiagnosticsSettingsView.swift) creates a [confirmation model](../../Where/WhereUI/Sources/Settings/DiagnosticPersonalDataConfirmation.swift) with its personal-data controls. Leaving discards an unanswered request. Turning sharing off goes straight to the process model.

The [dialog action](../../Where/WhereUI/Sources/Settings/DiagnosticPersonalDataToggle.swift) carries the policy revision that prompted the question. SwiftUI can dismiss the dialog before invoking that action, so the action needs its own copy. Confirmation checks the revision again, verifies that logging is still on and that a grant is still needed.

The [reporting model](../../Where/WhereUI/Sources/Settings/DiagnosticReportingSettingsModel.swift) still saves choices, applies policy, handles retries and supplies the effective state for disclosure. The toggle moved into its own file in `b5c77886c`.

## Execution record

| Current test source | Behavior exercised |
| --- | --- |
| [PlannedStaysModelTests](../../Where/WhereUI/Tests/PlannedStaysModelTests.swift) | Search for Nunavut, leave Home, reopen it and wait for an empty search field. Check that opening the editor again gets a fresh identity. |
| [PlannedStayEditorTests](../../Where/WhereUI/Tests/PlannedStayEditorTests.swift) | Hold a save across several fold layouts. Check for one mount, one write and the correct success or failure after release. |
| [MainTabsTestsDuo](../../Where/WhereUI/Tests/MainTabsTests.swift) | Change a date in the Locations sheet and resize. The same sheet and unsaved date survive. |
| [DiagnosticReportingSettingsModelTests](../../Where/WhereUI/Tests/DiagnosticReportingSettingsModelTests.swift) | Leave with the native dialog open and return. Check a stale revision, a valid grant after dialog dismissal and preservation of unrelated controls. |

The first Phase 2 run on November 27 passed 40 tests. Four snapshots covering Planned Stays, the editor and Privacy & Diagnostics matched byte for byte with recording off. Review also caught a test dependency on whether another suite had loaded the accessibility parser. The affected tests imported it explicitly for fresh simulator processes.

Before Elsewhere was withdrawn, the combined run passed 98 tests across 16 suites, including mounted diagnostics dismissal and the Flyover data and demo-world checks. The [series record](README.md#review-and-delivery) separates those runs from later checks.

During follow-up the Home test sometimes read the outgoing field while the navigation transition was still in progress. `3a0fb707f` waited for the reopened field to settle. The focused run then passed 41 tests on iPhone 17 with iOS 27.2. Four snapshots of Data, Settings, Planned Stays and Privacy & Diagnostics passed with recording off.

## Resume point

[PR #578](https://github.com/kyleve/Stuff/pull/578) merged the planner and diagnostics changes at `fd274c719`. No implementation remains. The mounted checks establish fold and save behavior. The nested picker's return to the same draft follows from where the host sits. The recorded checks do not identify a separate walkthrough of that path.
