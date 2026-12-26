# 03 — Send arrival notifications

- Status: complete
- Depends on: [01 — Settings navigation](01-settings-navigation.md) and [02 — Region welcome cards](02-region-welcome-cards.md)
- Shared context: [Overview](README.md)

## Summary

Travelers can miss a welcome when Where is closed or get two greetings at once when it is open.

1. **Opt in to arrival notifications on each device.** The switch starts off and iOS controls delivery timing.
2. **Use the card alone in the foreground.** A background notification attempt still leaves the card available on return.

## An arrival while Where is in the background

A traveler who has enabled alerts can receive “Welcome to Ontario” while Where is in the background.
When the traveler opens Where, a fresh fix in Ontario can still bring up the card.
If the traveler was already looking at Where, the card is enough.

The new Alerts page gave the switch a searchable home.
The shared stop record distinguishes this Ontario arrival from an earlier visit.
For each arrival, Where remembers whether it tried to notify and whether the traveler dismissed the card.

This completes [US-02 and US-03](README.md#user-stories) through [R-02 to R-04 and R-06](README.md#requirements).
The existing [scope boundaries](README.md#scope-boundaries) apply to location access, reminders, reporting and the single new switch.

## What turning the switch on means

**Settings → Alerts → Arrival notifications** starts Off on each device.
Turning it on can ask iOS for permission.
If iOS denies permission, [Settings](../../Where/WhereUI/Sources/Settings/ArrivalNotificationsSection.swift) keeps the choice and offers a link to system settings.
A location callback never prompts.

The Regions picker still decides which stops qualify.
**My regions** can alert on the return to New York after a quiet Ontario stop.
**None** disables the switch in its saved position and explains how to enable it again.
Search focuses the switch, and the [Insights & Accuracy guide](../../Where/WhereUI/Sources/Settings/FeaturePreviews/InsightsAccuracy/InsightsCorrectionAndAlertsSection.swift) links to Alerts.
Existing reminders and [issue alerts](../../Where/WhereCore/Sources/Reminders/DataIssueAlertScheduler.swift) retain their schedules.

## Why delivery checks the same decision twice

Imagine Where confirms a stop in the background and asks iOS whether notifications are allowed.
Before iOS answers, the traveler opens Where, sees the card and puts the phone away.
A simple check for “in the background” would pass both before and after the wait.
It could still send a redundant welcome.
Turning the switch Off and back On during that wait creates the same problem.

The initial proposal checked activity and permission before claiming the arrival.
The November 29 refinement and subsequent review made the timing precise.

1. **Establish background activity.** The [app runtime](../../Where/Where/Sources/RegularApplicationRuntime.swift) uses the phase across scenes. A location launch can establish a background wake with no visible scene. Otherwise the host must have observed foreground activity or a location wake before it trusts a background phase. Unknown startup, inactive and active phases stay quiet.
2. **Capture the decision at confirmation.** [RegionArrivals](../../Where/WhereCore/Sources/Location/RegionArrivals.swift) records the current period of background activity and the ID of the user's current opt-in before publishing the card. Only a newly eligible arrival confirmed by a committed live observation can proceed. Foreground lookups, replay and later changes to Settings cannot send a missed alert.
3. **Check again after asking iOS.** Permission must allow delivery. Both identifiers must still match, along with the recording session revision and current arrival. Leaving the background or switching Off breaks that continuity even if the final values look identical. Cancellation, retirement or selecting None also stops the attempt.

The [real app launch](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) supplies this activity and the system scheduler when it builds the recording services.
[Recording policy](../../Where/WhereCore/Sources/Devices/DeviceRecordingController.swift) still governs monitoring.
Background monitoring needs recording enabled and Always location access.
Demo fixtures can use a scheduler that does nothing, and tests can capture requests without posting a notification.

## Why a failed request stays claimed

The actor saves the arrival ID as attempted before calling the [local notification scheduler](../../Where/WhereCore/Sources/Reminders/RegionArrivalNotificationScheduler.swift).
The scheduler uses that ID in an immediate, localized request with the default sound and no badge.
If Where becomes active during submission, its foreground delegate recognizes the arrival identifier and suppresses presentation.
Other notifications keep their usual behavior.

An interruption between saving the claim and submitting can lose one alert.
After a restart, Where cannot tell whether iOS accepted the request.
Retrying could greet the traveler twice.
The decision in [Q-05](README.md#questions-and-resolutions) favors at most one attempt.
A failed submission logs no region or coordinate.
The claim leaves the matching card available, and a later return gets a new ID.

## What the tests distinguish

| Scenario | Evidence in the merged implementation |
| --- | --- |
| A visit arrives before recording finishes registration | The [Toronto integration test](../../Where/WhereCore/Tests/CurrentRegionResolverTests.swift) supplies a buffered visit and fresh streamed fix. The captured request and the card still pending on foreground lookup have the same ID. |
| Permission takes time or submission is interrupted | [Delivery tests](../../Where/WhereCore/Tests/RegionArrivalNotificationTests.swift) pause the operations, change activity or consent, and reopen saved state. They check claim timing, no retry, the remaining card and the localized request. |
| Foreground activity changes at launch or delivery | [Host tests](../../Where/Where/Tests/WhereRuntimeActivityTests.swift) exercise the launch phases. [Delegate tests](../../Where/WhereUI/Tests/WhereLaunchTests.swift) distinguish arrival identifiers from other alerts. |
| The user chooses None or permission is denied | [Mounted Alerts tests](../../Where/WhereUI/Tests/AlertsSettingsViewTests.swift) cover both saved switch positions and search. [Settings model tests](../../Where/WhereUI/Tests/RemindersSettingsModelTests.swift) cover permission and persistence. |

## What the merged PR verified

The [#624 merge record](https://github.com/kyleve/Stuff/pull/624) reports several runs on iPhone 17, iOS 27.2.
Counts refer to the revision and bundles selected for each run.

| Stage | Recorded result |
| --- | --- |
| Notification implementation, `a0552d72b` | `./test WhereCoreTests WhereUITests WhereTests` passed 1,720 tests. Focused runs also passed 84 lifecycle and arrival tests and 16 resolver tests. They covered a buffered wake, sparse observations and loss of When In Use permission. |
| Images and checks at that stage | `./test --record never WhereUISnapshotTests` passed 75 tests in 67 suites. Review matched 17 Alerts and feature guide images byte for byte, including the disabled saved-On fixture. All 30 architecture tests passed without violations. Swift formatting, nine string catalogs, SF Symbols and `git diff --check` passed. |
| Onboarding integration from `f2a197cb6` | Demo and developer onboarding each shared their sandbox preferences with their own arrival service. Independent review checked both callers and nine overlapping captures. The combined run passed 1,708 unit tests and 78 snapshot tests in 70 suites. Architecture, formatting, catalogs and symbols passed again. |
| Subsequent review | The three unit bundles passed 1,712 tests, including saved UUID compatibility, both switch positions and the queued permission race. Four Alerts captures matched byte for byte. |
| Wider unit and architecture checks | Adding WhereIntentsTests to the three unit bundles gave 1,745 passing tests. A focused run passed 16 checks of preview filtering, Flyover variants and the welcome model. All 32 architecture tests passed without violations. |
| Final Settings review | All 13 affected snapshot suites passed. Fourteen new accessibility annotations matched exactly and 12 existing gallery images stayed within tolerance. |

The merged PR also required production callers to supply service dependencies explicitly.
Tests and previews can choose named factories.
This matters for delivery because silently using the demo scheduler in the real app could leave a working card alongside an alert that never sends.
The [merge record](https://github.com/kyleve/Stuff/commit/1de847312be56e9f513e2e6076fd76cc21806e60) separates that wider audit and an unrelated Flyover browser timing fix from the arrival checks.

## Resume point

Implementation and review are complete.
The simulator and injected notification center establish when Where makes a request and what happens to the card.
**Real-trip timing is still unknown.** The owner reserved field testing to observe an actual iOS location wake, delivery and reopening in the same region.
The app cannot promise when iOS will wake it or present the alert.
