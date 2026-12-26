# Migrate presentation lifetimes and triggers

**Status: complete.** [#589](https://github.com/kyleve/Stuff/pull/589) merged at `626c2d441`. This was the only step and had no prerequisites. The [overview](README.md) records the requirements, exclusions and inventory.

## Summary

A late animation callback can affect a later presentation, while one update can trigger duplicate feedback.

1. **Give each presentation its own identity.** Closing an old calendar cannot clear the new one’s zoom state.
2. **Let repeated actions trigger feedback again.** Multiple changes in one view update can still coalesce.

## What happens when two cards trade places?

When two Locations cards trade places, Where needs to know which animation just finished. It may also need to request a haptic because the day counts changed. Finishing the wrong animation can move the cards out of order. Sending feedback once per changed card can buzz twice for a single update.

## Why the two values live in BroadwayCore

BroadwayCore already supplied values to WhereUI, Flyover and PeriscopeTools. Putting both types there let those modules keep their existing models and callbacks. Inspector added an explicit BroadwayCore dependency for the same reason.

- [`PresentationID<Owner>`](../../Shared/Broadway/BroadwayCore/Sources/PresentationID.swift) wraps a private UUID. Copies refer to the same run. The owner type prevents passing an editor ID to a calendar callback by mistake.
- [`EventTrigger`](../../Shared/Broadway/BroadwayCore/Sources/EventTrigger.swift) advances a private counter when its owner calls `fire()`. SwiftUI can compare the new value with a saved copy. Several changes between view updates can coalesce, so a consumer that must receive every occurrence needs a queue or stream.

Both values are hashable and sendable. The branch introduced them in `313ae5239` and migrated the original main inventory in `75dc71d46`.

## How the cards use both values

The [card model](../../Where/WhereUI/Sources/Primary/LocationCardsPresentationModel.swift) assigns an ID when it stages the swap. At release, the movement and event share that ID. A [separate task](../../Where/WhereUI/Sources/Primary/LocationCardsReconciliationModifier.swift) captures it for completion. A newer report can restart the task that updates counts without cancelling the one that finishes the swap.

This diagram follows one animated swap and omits layout measurements.

```mermaid
flowchart TD
    Stage[Stage a pending swap with a fresh ID] --> Release[Release the swap with the same ID]
    Release --> Feedback[Request feedback once for the update]
    Release --> Animate[Both animators observe the released ID]
    Release --> Wait[Wait for the motion to finish]
    Wait --> Check{Does the ID still match the released swap?}
    Check -->|Yes| Finish[Commit the new order and check for a waiting update]
    Check -->|No| Ignore[Leave the active movement alone]
```

Changing the year clears the movement. Both animators still observe the last released ID. Clearing that value too would itself change their trigger and could start motion during a quiet reset.

A count increase alone can also request feedback. The model combines both reasons before firing, so two increases and a swap in the same update still produce one request. The [model tests](../../Where/WhereUI/Tests/LocationCardsPresentationModelTests.swift) exercise the shared ID, stale completion and feedback behavior.

## Retrying without changing the data

In [Elsewhere](../../Where/WhereUI/Sources/Elsewhere/ElsewhereView.swift), tapping Retry changes one field of the task key. The report input and visibility remain independent reasons to restart the task. The loader still checks whether it can publish the result. Tapping Retry can start fresh work without giving an older request permission to overwrite it.

[PR #632](https://github.com/kyleve/Stuff/pull/632) later used the same pattern in the [planning region picker](../../Where/WhereUI/Sources/Forecasting/PlanningRegionPickerView.swift) to restart observation after a load failure.

## Calendar selection after #585 merged

[PR #585](https://github.com/kyleve/Stuff/pull/585) merged at `5674d5147` while this work was underway. On November 27, the migration expanded to include the new calendar.

[In #589](https://github.com/kyleve/Stuff/blob/626c2d441b04660cdcd2342ee22ed58369ef416d/Where/WhereUI/Sources/Primary/LocationsView.swift), `CalendarPresentations.select(region:presentation:)` allocated a fresh ID and stored zoom state under it. Independent review traced compact navigation, the expanded reveal and cleanup after an exit. The [original test](https://github.com/kyleve/Stuff/blob/626c2d441b04660cdcd2342ee22ed58369ef416d/Where/WhereUI/Tests/LocationsViewTests.swift) opened California twice and discarded the first opening. The second kept its zoom state.

[PR #620](https://github.com/kyleve/Stuff/pull/620) later put selection and zoom together in [`CalendarOpening`](../../Where/WhereUI/Sources/Primary/LocationsView.swift). Navigation owns the current opening. The [detail pane](../../Where/WhereUI/Sources/Primary/LocationDetailPaneContainer.swift) still checks opening IDs when revealing or removing calendars.

The [current test](../../Where/WhereUI/Tests/LocationsViewTests.swift) checks both ways of returning to California. If California is still selected, returning preserves the opening. Deselecting and reopening it gives it a fresh ID and independent zoom.

## Work on other branches

The November 27 comments fulfilled the requested handoff for R-03. The December 2 check compared those requests with the following revisions. Only the calendar migration landed through #589.

| Original comment | What happened |
| --- | --- |
| [#585 · calendar](https://github.com/kyleve/Stuff/pull/585#issuecomment-7231873113) | Found at `897ff79ef`. The migration moved to main as described above. |
| [#579 · photo editor](https://github.com/kyleve/Stuff/pull/579#issuecomment-7231873285) | Found at `39d7751e6`. The [branch at `1d2a3d5f3`](https://github.com/kyleve/Stuff/blob/1d2a3d5f3ac0a45da2c0cc685af4da523e3880ac/Where/WhereUI/Sources/Onboarding/PhotoStayReviewView.swift) now creates a fresh `PresentationID<EditSelection>` for Add and Edit. |
| [#306 · backup settings](https://github.com/kyleve/Stuff/pull/306#issuecomment-7231873496) | [`88d62375d`](https://github.com/kyleve/Stuff/blob/88d62375daecea7441718ea85fa54d4a56daf777/Where/WhereUI/Sources/Settings/BackupModel.swift) still uses a UUID for `BackupModel.appearanceGeneration`. Share one typed ID across activations until the section disappears, then invalidate it. Keep request IDs separate. |
| [#462 · icon preview](https://github.com/kyleve/Stuff/pull/462#issuecomment-7231873691) | [`AppIconPreviewPanel` at `4b7bcd4b2`](https://github.com/kyleve/Stuff/blob/4b7bcd4b2d97636ecb35169b1526cf11434c8ca4/Where/WhereUI/Sources/Settings/AppIconPreviewPanel.swift) still takes an integer. Pass the same trigger to the bounce and haptic, and update previews and tests. |
| [#464 · dependent theme](https://github.com/kyleve/Stuff/pull/464#issuecomment-7231873882) | [`5111206e9`](https://github.com/kyleve/Stuff/blob/5111206e9c9cd6f860bc6db103e57a7545e75356/Where/WhereUI/Sources/Settings/AppIconPreviewPanel.swift) inherits the integer. Carry #462’s change through and check the panel and previews at the tip. |

When reconciling the theme branches, follow the trigger from `AppIconView`. [PR #593](https://github.com/kyleve/Stuff/pull/593) moved the bounce on main to [`AppIconPreviewModeButton`](../../Where/WhereUI/Sources/Settings/AppIconPreviewModeButton.swift).

## Execution record and outcome

These results come from the November implementation and the [merge record](https://github.com/kyleve/Stuff/commit/626c2d441b04660cdcd2342ee22ed58369ef416d). The December comparison used source inspection only.

| Stage | Recorded checks |
| --- | --- |
| Shared values | `./test --only BroadwayCoreTests/PresentationIdentityTests` passed [both tests](../../Shared/Broadway/BroadwayCore/Tests/PresentationIdentityTests.swift) for fresh IDs, stable copies and successive firings. Architecture and host checks passed. |
| First migration | The [19 focused suites](#focused-suites) rebuilt the changed targets. Xcode reported 125 passes with no failures or skips. |
| After #585 | Four additional suites brought the total to 145 passes in 23 suites with no failures or skips. Architecture, host and SwiftFormat checks passed. |
| After #590 | Merging `4f234d621` required keeping the Region Days retry trigger alongside the reformatted refresh code. At `9cabc12e7` all 145 tests passed again. `WhereUISnapshotTests/RegionDaysViewSnapshotTests` passed with `--record never`. Architecture, host and SwiftFormat checks passed. |

The original runs used iPhone 17 on iOS 27.2. The checks covered requests for feedback and motion. Physical haptics and motion on a device were outside the run. `./swiftformat --lint`, `./sync-agents --check` and `git diff --check` also passed during implementation.

### Focused suites

The original commands used temporary files. To reconstruct the first list, save the 19 lines below to `/tmp/stuff-presentation-suites.txt`. For the second, copy the list to `/tmp/stuff-presentation-585-merged-suites.txt` and append `WhereUITests/LocationsViewTests`, `WhereUITests/LocationsViewTestsDuo`, `WhereUITests/CalendarContentViewTests` and `WhereUITests/PresenceTimelineListTests`, one per line.

```sh
./test --skip-architecture --skip-host-tests --no-generate --only-file /tmp/stuff-presentation-suites.txt
./test --only-file /tmp/stuff-presentation-585-merged-suites.txt
```

```text
BroadwayCoreTests/PresentationIdentityTests
FlyoverTests/FlyoverModelTests
FlyoverTests/FlyoverPreviewReadinessTests
InspectorTests/InspectorSwiftDataMutationTests
PeriscopeToolsTests/PeriscopeViewerModelTests
WhereUITests/PlannedStaysModelTests
WhereUITests/CalendarZoomTransitionStateTests
WhereUITests/CalendarZoomOverlayTests
WhereUITests/CalendarPresentationStateTests
WhereUITests/LocationCardRankingStackTests
WhereUITests/LocationCardsPresentationModelTests
WhereUITests/LocationCardsReconciliationModifierTests
WhereUITests/RankingAnimationLabModelTests
WhereUITests/DeviceLayoutLabViewTests
WhereUITests/WhereFlyoverLoaderTests
WhereUITests/RemindersSettingsModelTests
WhereUITests/YearReportModelTests
WhereUITests/ElsewhereModelTests
WhereUITests/DevicesSettingsModelTests
```
