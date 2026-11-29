# 03 — Send arrival notifications

- Status: executing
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
guard await arrivals.claimNotification(for: stop.id) else { return }
await scheduler.postWelcome(stop)
```

The runtime currently forwards only whether any scene is active. Preserve aggregate phase and positive evidence of a headless location wake at the host boundary. Foreground-inactive or undetermined launch state defers to the pending card. Recheck activity, scope, stop identity, permission and the switch before submission. Handle arrival requests specifically in the foreground notification delegate if activity changes during scheduling. Prompt for iOS notification permission on explicit enable. If permission is denied, retain the user's choice and expose the existing route to system settings. Sending an alert records delivery separately from card dismissal. [Scene activity](../../Where/Where/Sources/RegularApplicationRuntime.swift) · [Alert permission and scheduling](../../Where/WhereCore/Sources/Reminders/DataIssueAlertScheduler.swift) · [Settings conventions](../../Where/WhereUI/Sources/Settings/AGENTS.md)

## Steps and acceptance

1. Inject a scope-owned arrival notification scheduler into the real bootstrap. Demo and test scopes use explicit no-op or capturing schedulers. Register live-event delivery before opening recording authority. The shared actor already persists a stable arrival ID before publication and maintains a separate pending card.
2. Add the device-local on/off preference, initially Off. Wire the Alerts switch, localized explanation, permission recovery, typed search, guide and snapshots. When None is selected, explain the effective silence and preserve the switch. Enabling notifications can ask for iOS permission. Passive wakes never prompt.
3. Capture the switch and positive background/headless activity from the regular app runtime **when the stop is confirmed**. A queued foreground stop cannot turn into an alert when the app backgrounds, and switching On later cannot announce an earlier stop. Treat active, inactive and undetermined as ineligible. Check scene activity and permission, then atomically claim the current eligible arrival in its device/generation-bound state. Immediately submit a localized request with a stable arrival-specific identifier. The foreground delegate suppresses only arrival banners.
4. Use an at-most-once submission policy. The durable claim is written **before** submission. A process exit after the claim can lose that one alert. Reopening Where still shows the pending card. Never replay old deliveries on startup or after permission changes. Log a submission failure without region or coordinate and keep ordinary alert schedules intact.
5. Run focused Core delivery, UI Settings and host activity tests through `./test`, then `./test --architecture-only` and the Alerts/guide snapshot suites. The owner reserved the real-trip check for field testing on November 29. Verify the decision and request through the simulator and injected center in this PR. Record real-device wake and delivery timing as a field-validation limit.

| Check | Expected result |
| --- | --- |
| Same stop delivered twice, interrupted submission, process restart and option toggled during authorization | At most one local submission for that arrival. No catch-up alert. A later eligible return has a distinct ID. Test active → background and Off → On between confirmation and handling alongside the inverse changes. |
| Confirmed Ontario in background, active foreground, foreground-inactive and unknown startup | Only confirmed background or explicit location wake submits. The later foreground card remains available. An arrival delivered during activation has no foreground banner. Other reminder types retain their presentation. |
| Alerts Off, None, My regions on the return trip, denied iOS permission, scope retirement | Check the saved switch, effective eligibility, request count and pending card independently. A passive update never requests permission. |
| Settings direct route and search | Toggle and explanation are reachable, reflect system permission, and survive closing Settings. |

## Recovery and execution record

On restart the next live event is the only possible new submission. The saved claim prevents a duplicate if a process exits at the notification-center boundary. A failed add leaves card state intact. If authorization or the recording scope changes while awaiting the center, recheck before accepting a claim.

Draft refined November 29 against the implemented Settings destination and `RegionArrivals` event/acknowledgement state. Q-05 uses at-most-once submission. Independent plan review verified the interruption policy and identified an event-routing race. The revised steps check activity and opt-in both at confirmation and just before submission, independent of card dismissal. The Alerts destination is reachable in the hosted Settings tests, and the shared stop actor passed its Core simulator checks. Delivery work now consumes those interfaces. Screenshot assertions and the broader test run continue across the series. The coordinating agent owns publication and the final device-validation record.

- [x] Verify the prerequisite Settings route and shared Core stop, then promote the reviewed plan.
- [x] Implement delivery and exercise the host, permission, foreground delegate and scope-owned scheduler. The final `./test WhereCoreTests WhereUITests WhereTests` simulator run passed 1,720 tests. Focused runs also passed 84 lifecycle and arrival tests and 16 resolver tests, covering the buffered wake, sparse GPS heartbeats and loss of When In Use permission during a request.
- [x] Inspect the final Alerts and feature-guide captures. `./test --record never --review` with `AlertsSettingsViewSnapshotTests`, `InsightsAccuracyFeaturesViewSnapshotTests` and `PlacesYearFeaturesViewSnapshotTests` compared all 17 images byte for byte. The None fixture shows the saved On switch and the effective silence.
- [ ] Record device evidence or its limit, review and publish.
