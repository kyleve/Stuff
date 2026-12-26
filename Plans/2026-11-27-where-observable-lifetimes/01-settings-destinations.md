# 01 — Settings destinations

- Status: complete
- Dependencies: none
- [US-01 and US-04](README.md#user-stories) · [R-01, R-02 and R-07](README.md#requirements) · [X-01 through X-03](README.md#exclusions)

## Summary

Work started in Settings can finish after the user leaves and affect a later visit.

1. **Start each Data visit fresh.** A late backup cannot replace a newer archive or present its share sheet.
2. **Honor the latest alert choice across visits, even if an earlier permission request finishes last.**

## Two different consequences of leaving Settings

Suppose a backup is still reading evidence when someone leaves Data, opens Alerts and then comes back to try again. The first request may finish last. It must leave the new share sheet and its archive alone.

A similar sequence in Alerts has a different consequence. If someone turns on the daily summary, leaves and turns it off again, the scheduler must end up with the summary off even if the first change was still waiting for permission.

## Where the screens get their models

Before this change, [SettingsView](../../Where/WhereUI/Sources/Settings/SettingsView.swift) made both models when Settings opened. [WhereFlyoverWorld](../../Where/WhereUI/Sources/Developer/Flyover/WhereFlyoverWorld.swift) made another pair for its frames. Returning to Data within the same Settings presentation could reuse the first visit’s progress or error.

`5b2965ad0` moved creation into the destinations. Ordinary navigation, search results and Flyover now use the same Data and Alerts hosts. SwiftUI gives each mounted destination its model, and a fixture can still supply a prepared instance to the content. The route switch originally lived in SettingsView. Since `0159b3abc` it lives in [SettingsDestinationView](../../Where/WhereUI/Sources/Settings/SettingsDestinationView.swift).

The [Settings](../../Where/WhereUI/Sources/Settings/AGENTS.md) and [backup](../../Where/WhereCore/Sources/Backup/AGENTS.md) contracts still govern navigation, reset, erase and archive handling. This change preserved those policies and the manual issue scan.

## Why Data cancels an export

The first implementation let accepted archive work finish and queued another export behind it. That could make a reopened screen wait for a file nobody was going to share. [Review on November 27](https://github.com/kyleve/Stuff/pull/578#discussion_r4724179459) changed R-01 at branch revision `6b88da9c2`. The fix in `6c8c0f715` protects the presenter, the progress display and the file separately.

1. [DataSettingsView](../../Where/WhereUI/Sources/Settings/DataSettingsView.swift) starts a view task keyed by a request ID. The view clears the ID on disappearance. When the export returns, the task checks cancellation and the current ID before presenting the share sheet. The presenter sits outside the form row that changes when progress ends.
2. [BackupModel](../../Where/WhereUI/Sources/Settings/BackupModel.swift) resets progress when work ends and suppresses errors from a canceled request. Reopening creates an idle model even if an old read has yet to return.
3. [BackupCoordinator](../../Where/WhereCore/Sources/Backup/BackupCoordinator.swift) checks cancellation on entry, while loading evidence and before compression. A detached ZIP operation already in progress can finish. If the coordinator sees cancellation when the file returns, it removes only that request's directory. The retry can therefore keep its own archive registered for discard or cleanup on the next export.

## Why Alerts keeps applying changes

[RemindersSettingsModel](../../Where/WhereUI/Sources/Settings/RemindersSettingsModel.swift) writes each preference immediately. Previously the model started independent tasks to apply edits. Even if one screen applied its own edits in order, work from the first visit could still overwrite the second.

[WhereSession](../../Where/WhereUI/Sources/Model/WhereSession.swift) keeps the latest task for each kind of notification. Each task waits for the previous one of that kind and then reads the current preferences. Edits, [launch steps](../../Where/WhereUI/Sources/Launch/WhereLaunchSteps.swift) and foreground refresh all use this path. Independent launch steps can still run concurrently. When the session retires, it refuses new requests, skips queued work that has yet to start and waits for the task chains to finish.

Review found one dependency across those chains. The reminder scheduler also sets the app badge, which counts unresolved issues when issue alerts are enabled. An explicit issue-alert edit therefore waits for the issue-alert permission request before updating the badge. Otherwise it could calculate the badge with the old authorization.

A new [Alerts view](../../Where/WhereUI/Sources/Settings/AlertsSettingsView.swift) reads saved values and refreshes permission. It ignores canceled or superseded authorization reads.

Later, [#589](https://github.com/kyleve/Stuff/pull/589) replaced the refresh counter with an `EventTrigger`. [#624](https://github.com/kyleve/Stuff/pull/624) added arrival permission to the session’s work and moved the manual scan into [Data Resolution](../../Where/WhereUI/Sources/Settings/DataResolutionSettingsView.swift).

## Execution record

The November 27 checks tested different parts of the sequence.

| Check | What it demonstrates |
| --- | --- |
| [BackupModelTests](../../Where/WhereUI/Tests/BackupModelTests.swift), held read | The test store pauses the first read. A fresh model completes its retry before the test releases the canceled read. The test opens the retry archive and verifies that discard still removes it. |
| Same suite, mounted Settings | The test switches from Data to Alerts during a held read. It releases the read, reopens Data, exports and waits for native share sheet dismissal before cleanup. |
| [RemindersSettingsModelTests](../../Where/WhereUI/Tests/RemindersSettingsModelTests.swift) | A second model reads the saved summary choice and changes it while the scheduler is still applying the first change. Once both finish, preferences and the scheduler agree. |
| Alerts and captures | The [original Alerts view test](https://github.com/kyleve/Stuff/blob/fd274c719a185c222f021108111389e0eb98fcf3/Where/WhereUI/Tests/AlertsSettingsViewTests.swift) mounted the form. Settled Data and Settings images checked appearance separately. |

The held-read test exercises cancellation before compression. The cleanup of a ZIP that finishes late is visible in source. The [mounted Alerts search test](../../Where/WhereUI/Tests/AlertsSettingsViewTests.swift) came later with #624.

The initial batch across Phase 1 passed 51 tests. A subsequent iPhone 17 run passed the five Settings and backup suites, including `WhereSessionTests`. The combined run had one Elsewhere interaction failure, covered in [Plan 02](02-elsewhere-flow.md#execution-record). The early queued-export check describes the design before review.

At `3a0fb707f`, the replacement held-read check passed in the 41-test run on iPhone 17 with iOS 27.2. That run covered BackupModel, [BackupCoordinator](../../Where/WhereCore/Tests/BackupCoordinatorTests.swift), PlannedStaysModel, RemindersSettingsModel and AlertsSettingsView. The [series record](README.md#review-and-delivery) shows which architecture and snapshot checks ran at each stage.

## Resume point

[PR #578](https://github.com/kyleve/Stuff/pull/578) merged at `fd274c719`. No implementation remains. The recorded checks leave physical-device sharing and a full interactive Flyover walkthrough unverified. They also do not establish every combination of search, compact and expanded navigation proposed in the original checklist.
