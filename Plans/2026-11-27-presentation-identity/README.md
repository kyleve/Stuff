# Presentation identity and repeatable events

Open California’s calendar, switch regions, then reopen California before the first calendar’s exit animation finishes. Both openings refer to the same region. If the old animation cleans up by region, it can take the new calendar’s zoom state with it.

Now tap the same unavailable month twice. The month stays the same, but each tap should request feedback. SwiftUI needs a value that changes on each rejection.

Both patterns used to look like ordinary UUIDs or counters. A reviewer had to follow every caller to work out when a value should change. [PR #589](https://github.com/kyleve/Stuff/pull/589) gave the two patterns names in [BroadwayCore](../../Shared/Broadway/BroadwayCore/README.md#presentation-identity-and-repeatable-actions).

## Stories and requirements

- **S-01 and R-01.** A reviewer can follow one opening or animation from start to finish. Its owner stores a fresh `PresentationID<Owner>`, carries it through each phase and checks it when a delayed callback arrives.
- **S-02 and R-02.** A reviewer can see exactly when an action requests feedback or restarts work, even if the input stays the same. The owner calls `fire()` on a stored `EventTrigger` when the action occurs.
- **R-03.** Trace these uses in production Swift on main and in the changes on open PRs. Record which uses qualify, which stay as they are and how the migration was checked.
- **X-01.** Preserve domain identities, ordered revisions, ordinary counts and the checks that cancel or reject stale asynchronous work.

[01 — Migrate presentation lifetimes and triggers](01-migrate.md) covers both stories and all three requirements. [STU-351](https://linear.app/kve/issue/STU-351) tracks the work.

## Inventory

Discovery began at `fd274c719`, after the [planner discussion](https://github.com/kyleve/Stuff/pull/578#discussion_r4724858956). The review followed UUID creation and counter changes to the code that presented an item, animated it, requested feedback, restarted a task or handled completion. The table includes the calendar opening that reached main during the migration.

| What the app needs to distinguish | Where #589 used a presentation ID |
| --- | --- |
| Reopening the same item | `PlannedStaysModel.EditorRoute` and `LocationsView.CalendarSelection` |
| Two runs of the same motion | `CalendarZoomTransitionState` carries one ID from `Source` to `Plan`. Location cards share one between `OvertakeMovement` and `OvertakeEvent`. |
| Showing the same content again | `DeveloperToastCenter.Toast`, Periscope’s `NDJSONExport` and `DevicesSettingsModel.Failure` |

The [migration diff](https://github.com/kyleve/Stuff/pull/589/files) shows how each of these fields became an event trigger. The names below are the ones a reader will find before the change.

| Repeated action | Original field |
| --- | --- |
| Request feedback as location cards update | `LocationCardsPresentationModel.feedbackTrigger` |
| Tap an unavailable month | `CalendarPresentationState.rejectionCount` |
| Toggle the app icon preview | `AppIconView.appearanceToggles` |
| Retry a load | `retrySequence` in Elsewhere and Region Days |
| Retry a developer preview | `request` in `WhereDemoWorldModel` and `WhereFlyoverLoader` |
| Refresh Resolve after a manual scan | `YearReportModel.manualScanToken` |
| Recheck notification permission | `WhereSession.notificationConfigurationRevision` |
| Refresh Inspector after a successful mutation | `InspectorSwiftDataModel.mutationGeneration` |
| Reset a Flyover screen, even to the same variant | `FlyoverFrameState.generation` |

### Why some UUIDs and counters stayed

Device settings can show the same failure again. Each display gets a fresh ID, while the row’s `OperationFailure` still identifies the underlying error. Likewise, a manual rescan can refresh Resolve even if the evidence is unchanged. `YearReportModel.evidenceRevision` and `RegionCardLocations.ID` still identify data snapshots.

Diagnostics, scanning, artwork, export preparation, forecasts and Elsewhere loaders still guard asynchronous results. Scroll restoration checks `BScrollPosition.userRevision`. Flyover tests count changes to readiness expectations with `expectationGeneration`. Recording, compatibility, storage, tracing and installer revisions also kept their original meanings under X-01.

### What the open PRs added

On November 27 the review covered 24 open PRs. For each one, the comparison started where its branch diverged from its own base. Five needed a [migration comment](01-migrate.md#work-on-other-branches). They covered the Locations calendar, the photo stay editor, the backup screen and two related theme branches.

The photo scan attempt in #579 and backup requests in #306 still identify asynchronous work. The same reasoning applied to the camera’s `RunID` in #312 and the polling, frame and worker generations in #293 and #295.

The remaining branches were #47, #185, #353, #418, #424, #425, #454, #458, #460, #461, #484, #547, #570, #573, #575 and #577. A final pass added [#590](https://github.com/kyleve/Stuff/pull/590) at `ba230105e`. Its formatting changes introduced no new use, though they overlapped the Region Days edit.

## Questions

- **Q-01 · closed.** On November 27 the user approved separate types for an opening and a repeated action. That decision shaped R-01 and R-02 and the inventory criteria in R-03.
- **Q-02 · closed.** For R-03 the user chose comments asking each open PR to migrate before merging. When #585 reached main, the user asked to include its calendar change directly in #589.

## Execution order and review

The November 27 review checked allocation, consumers, cancellation and tests for both stories. Independent review found the two developer retries and the backup appearance guard. It also distinguished the displayed device failure from the operation error. These findings are included above and in the [migration record](01-migrate.md).

## Checkpoint

**Complete.** The November 27 request covered inventory and implementation. [#589](https://github.com/kyleve/Stuff/pull/589) merged at `626c2d441`. The December 2 comparison against main at `e7f6b738b` found that [calendar ownership changed](01-migrate.md#calendar-selection-after-585-merged) and the per-opening ID survived. No step remains in this series. Of the four commented PRs still open, #579 has adopted its change. The [other three](01-migrate.md#work-on-other-branches) still need attention on their own branches.
