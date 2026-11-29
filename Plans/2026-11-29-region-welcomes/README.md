# Where region welcomes and Settings

Where should welcome a traveler when the device confirms a stop in a new region. A traveler who tracks New York can choose whether Ontario qualifies, and whether Where sends a local notification when the app is in the background. The same confirmed stop drives the card and the notification.

## Planning checkpoint

The owner requested planning and a review PR on November 29, 2026. Source baseline is `a55869134`. Discovery and product decisions are complete. The planning handoff contains two reviewed, ready plans and one later outline. A new execution request can start the Settings split or the welcome-card plan. Refine the notification outline after both land. [STU-354](https://linear.app/kve/issue/STU-354/add-region-welcome-choices-and-arrival-notifications-in-where-settings)

## User stories

| ID | Outcome |
| --- | --- |
| US-01 | As a traveler, I can choose which regions welcome me, including a province outside my tracked list, without changing my day counts. |
| US-02 | As a traveler with Where in the background, I can opt into an arrival alert and see the card when I next open Where there. Flying over a region stays quiet. |
| US-03 | As someone configuring Where, I can find region choices, alerts, data quality tools, storage and privacy where I expect them, including through search. |

## Requirements

| ID | Behavior | Story | Owner |
| --- | --- | --- | --- |
| R-01 | Put **Region welcome cards** in Settings → Regions with **All regions**, **My regions** and **None**. Fresh installs and previously enabled cards use All regions. Explicit Off becomes None. A saved new choice wins. Move the DEBUG card reset with the control. | US-01, US-03 | [02](02-region-welcome-cards.md) |
| R-02 | All regions includes every identifiable region with catalog geometry. My regions greets only tracked destinations. A confirmed stop outside the tracked set still makes a subsequent return to New York a new arrival. None silences both channels. An unknown location never gets a named greeting. | US-01, US-02 | [02](02-region-welcome-cards.md), [03](03-arrival-notifications.md) |
| R-03 | Use one confirmed change of stop for both channels. A lone fix, border uncertainty, overflight, duplicate observation or elapsed time without observations cannot establish a stop. Quietly seed missing history. Show a card for an eligible stop in an active scene or when the user next opens Where there. | US-01, US-02 | [02](02-region-welcome-cards.md), [03](03-arrival-notifications.md) |
| R-04 | Add an on/off **Arrival notifications** setting under Alerts. Start Off. When enabled and authorized, send one local “Welcome to X” notification for an eligible background arrival. Showing a foreground card suppresses the banner. A background notification leaves the card available on next open in that region. | US-02, US-03 | [03](03-arrival-notifications.md) |
| R-05 | Split **Alerts & Data Resolution** into **Alerts** and a single **Data resolution** page immediately below it. Move the drift threshold and Find issues there. Keep issue-alert preferences with the other notifications. | US-03 | [01](01-settings-navigation.md) |
| R-06 | Place **Data** and **Privacy & Diagnostics**, in that order, immediately above **Explore Features**. Moved controls remain reachable through Settings search, and guides, accessibility, snapshots and Flyover reflect the destinations. | US-03 | [01](01-settings-navigation.md), [02](02-region-welcome-cards.md), [03](03-arrival-notifications.md) |

## What the traveler sees

Assume this installation has already established New York as its baseline, New York is tracked and Ontario is not. The alert column assumes Where is in the background with recording and iOS notifications authorized.

| Card picker | Confirmed stop in Ontario | Confirmed stop back in New York | Arrival alerts with the switch On |
| --- | --- | --- | --- |
| All regions | Ontario card | New York card | Ontario, then New York |
| My regions | Quiet | New York card | New York only |
| None | Quiet | Quiet | Quiet |

Turning alerts Off leaves the card behavior in the table. With alerts On, opening Where after the Ontario notification still shows the Ontario card if Ontario is the current stop. A later confirmed stop supersedes an unseen card from an earlier destination.

## Scope boundaries

| ID | Boundary |
| --- | --- |
| X-01 | Welcome eligibility is device-local presentation. Preserve tracked-region membership, attribution, day totals, manual assertions, Elsewhere reports, widget data and the backup format. Use bundled geometry for named regions. |
| X-02 | Use the installation’s authorized location stream, bounded foreground acquisition and at most one coalesced corroborating fix per ongoing visit in the background. Continuous tracking, new geofences, remote push and a guaranteed delivery time are outside scope. Imports, other devices and historical reviews cannot generate local arrivals. |
| X-03 | Preserve existing reminders, issue scans, recording consent, Settings save/cancel behavior and the card’s visual treatment. The only new notification control is the on/off switch. |

## Research and design decisions

| Observed at `a55869134` | Design consequence |
| --- | --- |
| [MainTabs](../../Where/WhereUI/Sources/MainTabs.swift) starts a foreground lookup. [CurrentRegionResolver](../../Where/WhereCore/Sources/Location/CurrentRegionResolver.swift) checks recording authority, fix age, accuracy and distance inside tracked geometry. [LocationWelcomeModel](../../Where/WhereUI/Sources/Primary/LocationWelcomeModel.swift) seeds the first region quietly and records a subsequent card on dismissal. | Keep confidence and access recovery. Add positive stop evidence and a transition identity distinct from card dismissal. The old saved region can seed the new device-local baseline. |
| [RegionAttribution](../../Where/WhereCore/Sources/RegionAttribution.swift) swaps immutable tracked geometry after commits. [ElsewhereResolver](../../Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift) lazily loads the catalog for display. Ontario is identifiable from a Toronto coordinate in this catalog. [RegionKit coverage](../../Where/RegionKit/README.md#per-region-geometry) | Reuse catalog geometry and boundary confidence on demand. A confirmed stop and eligibility are separate decisions. The new lookup never credits Ontario as a tracked day. |
| [CoreLocationSource](../../Where/WhereCore/Sources/Location/CoreLocationSource.swift) currently folds arrival and departure visit callbacks into the same sample source. [Ground inference](../../Where/WhereCore/Sources/DataResolution/Flights/FlightGroundInference.swift) includes both stationary and moving-ground modes. | Preserve live visit phase for stop detection, or confirm a bounded stationary cluster. Moving slowly alone is insufficient. An ongoing visit has an arrival and no known departure. [Apple arrival date](https://developer.apple.com/documentation/corelocation/clvisit/arrivaldate) · [Apple departure date](https://developer.apple.com/documentation/corelocation/clvisit/departuredate) |
| [LocationIngestor](../../Where/WhereCore/Sources/Location/LocationIngestor.swift) distinguishes generation-checked live commits from restored backlog. [WhereServices](../../Where/WhereCore/Sources/WhereServices.swift) receives that distinction. The [runtime](../../Where/Where/Sources/RegularApplicationRuntime.swift) owns aggregate scene activity. The [notification delegate](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) currently banners every foreground notification. | Keep stop recognition in WhereCore, snapshot its current state for foreground consumers and deliver notifications only from a live, authorized real scope. Isolate arrival-specific banner handling. |
| [SettingsSearch](../../Where/WhereUI/Sources/Settings/SettingsSearch.swift) owns section order and typed search. [RegionsSettingsView](../../Where/WhereUI/Sources/Regions/RegionsSettingsView.swift) stages edits until Done. The [Settings root](../../Where/WhereUI/Sources/Settings/SettingsView.swift) currently opens Regions as a sheet. | Carry focus into the loaded Regions sheet and stage the picker. Keep the new Data resolution route a pushed page. |

## Execution order and horizon

1. [Settings navigation](01-settings-navigation.md) moves existing controls and can ship independently.
2. [Region welcome cards and confirmed stops](02-region-welcome-cards.md) adds the picker, recognition of stops outside tracked regions, and the shared event. The first two plans are the detailed horizon.
3. [Arrival notifications](03-arrival-notifications.md) consumes the confirmed stop. Refine the outline against step 1’s Alerts destination and step 2’s actual event identity, persisted state and replay tests before implementation.

The numbered plans contain the Mermaid flows and Swift sketches. Each step owns its progress and execution evidence.

## Questions and resolutions

| ID | Status | Decision, source and integration |
| --- | --- | --- |
| Q-01 | closed | On November 29 the owner chose to expand existing On to All regions. Fresh and implicitly enabled installations also default to All regions, and explicit Off maps to None. Integrated into R-01 and plan 02. |
| Q-02 | closed | The owner confirmed on November 29 that a background alert leaves the card available on next open. R-03/R-04 and plans 02/03 separate the two delivery records. |
| Q-03 | closed | The owner clarified on November 29 that evidence of a stop drives **both** surfaces. R-03 and plan 02 require positive evidence and include overflight and single-fix regressions. |
| Q-04 | closed | The owner confirmed on November 29 that My regions welcomes the traveler back to New York after an untracked Ontario stop. R-02 and the trip matrix retain this transition even though Ontario gets no greeting. |
| Q-05 | deferred | How should an interrupted immediate notification request be reconciled on relaunch? This is an engineering decision for [03](03-arrival-notifications.md). Refine against the persisted transition identity from 02 and a fake notification center that can simulate interruption before and after submission. Step 03 needs that answer before readiness. Steps 01 and 02 can proceed from their own acceptance criteria. |

Starting arrival notifications Off and using the in-app card when Where is active follow the opt-in behavior proposed in the preceding product discussion. With None selected, remember the alert switch and explain that it follows the Regions picker. Changing a setting alone does not announce an arrival.

## Plan review and delivery

November 29 review at `a55869134` covered all six requirements, exclusions, dependencies and proposed checks. Independent review identified gaps in Settings saves, delivery routing and state ownership. Plan 02 now allows a scope-only save when picks are empty or fail to load. Plan 03 depends on the new Alerts destination and distinguishes a confirmed background wake from foreground-inactive or undetermined activity. Plan 02 also tests slow motion within the existing flight-ground radius and schedules visit corroboration outside the ingest hook. Pending arrivals are scoped to the backup-excluded installation identity as well as the data generation.

Plans 01 and 02 are ready for an execution request. Plan 03 is an outline with Q-05 due at refinement. The review checked repository links and diagram structure. Mermaid rendering, Swift compilation, simulator interactions and physical-device delivery have no execution evidence in this planning PR. [Planning PR for this branch](https://github.com/kyleve/Stuff/pulls?q=is%3Apr+head%3Acodex%2Fregion-welcomes-plan)
