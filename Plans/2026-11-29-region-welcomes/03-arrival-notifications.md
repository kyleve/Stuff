# 03 — Send arrival notifications

- Status: outline
- Depends on: [01 — Settings navigation](01-settings-navigation.md) and [02 — Region welcome cards](02-region-welcome-cards.md)
- Shared context: [Overview](README.md)

## Intended outcome

With **All regions** and arrival notifications enabled, a traveler who stops in Ontario can receive “Welcome to Ontario” while Where is in the background. Opening Where still shows the Ontario card. If Where is active when the stop is confirmed, the card handles the welcome without a second banner.

## Requirements and boundaries

| Story | Requirement | Contribution |
| --- | --- | --- |
| [US-02](README.md#user-stories) | [R-02](README.md#requirements) | Apply the scope selected under R-01 to notification eligibility. Unknown destinations stay quiet. |
| [US-02](README.md#user-stories) | [R-03](README.md#requirements) | Consume the same confirmed stop as the card. A flight crossing a province supplies no welcome by itself. |
| [US-02, US-03](README.md#user-stories) | [R-04](README.md#requirements) | Add **Arrival notifications** under Alerts, initially Off. Preserve its saved value when None silences welcomes. |
| [US-03](README.md#user-stories) | [R-06](README.md#requirements) | Make the switch searchable and reflect it in accessibility, the [feature guide](../../Where/WhereUI/Sources/Settings/FeaturePreviews/InsightsAccuracy/InsightsCorrectionAndAlertsSection.swift), snapshots and Flyover. |

The arrival work respects [X-01, X-02 and X-03](README.md#scope-boundaries). Report attribution, passive GPS collection and the schedules and foreground presentation of existing alerts keep their own policies.

## Known design and assumptions

Plan 02 owns stop detection, scope migration and card state. Previously enabled cards and new installs use All regions. Previously disabled cards use None. With My regions, a confirmed stop in untracked Ontario advances the trip history quietly, making a subsequent confirmed return to tracked New York eligible.

```mermaid
flowchart LR
    Live["Committed local fix (existing)"] --> Stop["Confirmed stop (plan 02)"]
    Stop --> Card["Pending card (plan 02)"]
    Stop --> Alert["Arrival eligibility (proposed)"]
    Alert --> Center["iOS notification center (existing)"]
```

The app prepares its location source during a headless launch. Background delivery requires a committed live sample from this recording installation in the real, admitted scope. Outbox replay, imported history and remote changes cannot create arrivals. Recording On and Always location access enable background monitoring. iOS controls wake and notification timing. [Launch wiring](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) · [Location ingest](../../Where/WhereCore/Sources/Location/LocationIngestor.swift) · [Recording policy](../../Where/WhereCore/Sources/Devices/DeviceRecordingController.swift)

```swift
// Proposed routing for a confirmed stop. Plan 02 owns the pending card.
guard scope.includes(stop.region), arrivalAlertsEnabled else { return }
guard activity.isConfirmedBackgroundOrLocationWake else { return }
guard await scheduler.isAuthorized() else { return }
await delivery.requestOnce(for: stop) // Retry and cancellation policy: Q-05.
```

The runtime currently forwards only whether any scene is active. Preserve aggregate phase and positive evidence of a headless location wake at the host boundary. Foreground-inactive or undetermined launch state defers to the pending card. Recheck activity, scope, stop identity, permission and the switch before submission. Handle arrival requests specifically in the foreground notification delegate if activity changes during scheduling. Prompt for iOS notification permission on explicit enable. If permission is denied, retain the user's choice and expose the existing route to system settings. Sending an alert records delivery separately from card dismissal. [Scene activity](../../Where/Where/Sources/RegularApplicationRuntime.swift) · [Alert permission and scheduling](../../Where/WhereCore/Sources/Reminders/DataIssueAlertScheduler.swift) · [Settings conventions](../../Where/WhereUI/Sources/Settings/AGENTS.md)

## Questions, refinement and evidence

Refine this outline once plan 01 supplies the Alerts destination and plan 02 demonstrates a stable stop identity through foreground/background overlap and relaunch. Resolve [Q-05](README.md#questions-and-resolutions) against those results. Persisting a delivery claim before submission can lose a welcome on interruption. Recording it after submission can repeat an alert if the process exits in between. Exercise both failure windows with an injected notification center, then document the retry boundary and test it.

Verify one alert for repeated fixes at the same stop, quiet first establishment, successful background delivery followed by a pending card, and a foreground transition without a duplicate banner. Cover foreground-inactive and unclassified launch, permission denial, turning the switch off during delivery, None followed by restoring a scope, and the New York return trip. Use a physical recording device to verify background delivery and foreground suppression. Record any OS delivery delay separately from the stop decision.

## Decisions and resume point

The owner's November 29 decisions establish a confirmed stop for both channels and preserve the card after a background alert. After 01 and 02 land, inspect the Alerts destination, the event and device evidence, resolve Q-05 and develop the executable checks. Implementation has not started.
