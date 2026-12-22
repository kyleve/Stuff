# WhereUI

The SwiftUI layer of the **Where** app: every screen the user sees, the shared
components, and the `@Observable` view models that turn
`WhereCore`'s domain services into something SwiftUI can render. It sits on top
of `WhereCore` (domain, persistence, GPS) and `RegionKit` (geometry) — both of
which stay UI-free — and leans on the Broadway design system for its tokens. The
app target is a thin shell that builds a model at launch and shows WhereUI's
`RootView`. The in-app widget gallery uses [WhereWidgetUI](../WhereWidgetUI)
to render the same views as the widget extension.

For the module's *rules* — the domain/presentation layering, localization,
required previews, and how to extend the `WhereStylesheet` design system — see
the feature [`Where/AGENTS.md`](../AGENTS.md) and this module's
[`AGENTS.md`](AGENTS.md). This file is the human-facing tour.

## What you get

Locations shows every configured primary region with recorded days.
If the selected year includes visits outside those regions, **Elsewhere**
appears at the bottom of the Locations browse pane. The row stays pinned above
the tab bar and its location status accessory. Cards scroll behind the row,
and the bottom inset lets the last item scroll fully above it. If all visits
were elsewhere, Locations explains why there are no primary cards and keeps
the same row.

The row counts distinct days with a visit outside the primary regions. A day
spent in a primary region and two other regions counts once in the row and
once on each of the three region cards.

Tap the row to reveal compact cards, even for a single region. A light haptic
accompanies the opening. The primary cards fade as the Elsewhere cards rise
on the same background. The list scrolls when the cards exceed the available
height. Tap the row again or tap above the list to close it. You can also drag
the row up or down. Reduce Motion disables dragging and uses a fade alone.

The catalog covers US jurisdictions, Canadian provinces and territories, and
12 European countries. Unknown visits stay under Other. Each card shows
distinct recorded days and can include a place label. Selecting a card opens
its day list in a sheet. The list and map use the same resolved visits as
the card. Day actions open the existing correction flow. Inferred names do
not change calendar, report, or widget totals. Catalog names and counts work
offline. Failed refreshes retain successful same-year content and offer retry.

Completed flights appear in both history views. The calendar shows an airplane on each local flight day. Attachments and flights share one badge at the top-right of the day. The badge widens when both icons are present.
Each calendar month is one accessibility element. Its label gives regional totals; its value reads chronological stay spans with dated attachment and flight cues.
Tap any detailed date to inspect it, or hold briefly and slide across visible dates. Lifting keeps the last card open, even between dates. The date outline contracts once on release with a light haptic. Reduce Motion keeps the outline steady and retains the haptic. Ordinary swipes scroll. VoiceOver's **Inspect days** action starts on a visible day. Previous and next actions reveal rows in adjacent months using the existing month scroll targets.

`MainTabs` places the BroadwayUI tooltip container above the tab content and below the welcome overlay. The calendar and any visible Locations cards keep updating underneath. The Standard theme uses a short blur to let calendar colors show through. The blur increases at accessibility text sizes to keep larger month headings from competing with the controls. The system background tint stays at 10%, or 80% with Reduce Transparency. Flat uses opaque paper. Reduce Motion switches to a fade and immediate repositioning.

**View attachments** opens that date's saved items, including notes, independently of flight details. Your Year and Locations own the sheet so it can stay open when the calendar moves between panes. A standalone calendar uses the same presenter. Settings and the calendar use the evidence calendar for dates and spoken times. The viewer reads the current record and optional file together, checking the selected day in that calendar. If the item moved or disappeared, it stays on the original date and shows an unavailable state.

The calendar initially opens at full size. It remembers the last zoom level separately for Your Year and each region through `WherePreferences`.
`CalendarContentView` accepts an optional `CalendarZoomKey`; `nil` keeps zoom in memory without reading or writing preferences.
Pinch inward or tap Show Year to see all twelve months in a three-column overview.
Tap a month or pinch outward on it to zoom straight to that month. Day tooltips are available in the full-size grid.
The full-size estimate panel sits below the overview grid. Tapping it opens its position in the detailed calendar.
Visible months move and scale between their measured positions in each zoom level. The estimate panel moves at full size. `CalendarZoomTransitionState` accepts the nearest reachable position when a scroll edge prevents exact alignment. If the mode change finishes before the destination is ready, the outgoing tiles crossfade to the live calendar. Input returns when the tile movement or fallback fade finishes. Reduce Motion uses the ordinary crossfade without blocking input.
Gray month titles and day numbers mark months unavailable in the full-size view. Their region and projection colors remain visible. Tapping an unavailable month keeps the overview open, gives a light haptic and briefly shakes the tile. VoiceOver announces that the month is unavailable.
The overview uses stronger region fills, with extra opacity in dark mode. Future plans retain diagonal stripes; possible dates retain hollow dots and dashed outlines.
Month cards are transparent in both zoom levels, so the screen background shows through. The current month uses an accent outline and title.
Future months included by planning remain available. Accessibility text sizes use one column; Reduce Motion replaces the shake with an outline pulse.

The timeline inserts a plane in a circle at departure, with supported travel periods beside the rail.
When arrival timing is uncertain, it labels that uncertainty and shows the later ground observation separately.
A flight can split a displayed regional stay into segments without changing residency totals.
A stay that began before departure and ends that day remains intact before the flight. The arrival stay follows the flight.
Shorter visits interrupt longer displayed stays at their start day. Shared days remain counted once for each region.
One-day recorded visits use less vertical padding and grow with their text instead of reserving the minimum height of longer stays.
These indicators have no separate action and remain visible after correction dismissal.

On a pinned, combined Timeline ribbon, brackets mark the dates of the recorded card at the midpoint of the visible list. Its circle on the rail gets a heavier stroke. Gaps, flights, plans and estimates clear both marks. A split stay marks only the displayed segment. Reduce Motion shows the change immediately. Neither mark changes the scroll position or adds a VoiceOver stop.

### App shell & view models

- **`WhereCompatibilityModel` / `DataCompatibilityView`** — process-owned monitoring and a history-free lockout screen.
  The update-required screen shows the newer version’s localized reason when available, alongside the update instructions.
  Verification precedes onboarding discovery, import recovery, and scope construction, including headless launches.
  The launch gate, store opening, and first foreground activation can share a successful check for up to five seconds. A long pause in setup therefore requires another check before opening history. Later foreground activations, CloudKit pushes, remote imports, and Retry always request verification.
  While the app is active, a timer catches missed notifications. It checks every ten minutes while access is verified, every 30 seconds while waiting for a recording device to publish the version, and every minute in other recovery states. If a push changes the required interval, the new wait starts immediately.
  The pulsing launch screen stays mounted while Where checks iCloud. If verification takes a while, the usual “Getting things ready…” caption stays visible as the store opens.
  If access is blocked, `RootView` replaces the launch or session with the recovery screen. The compatibility monitor stops recording and retires the old scope through the launch runner. If access returns during shutdown, the splash keeps the old history hidden until the scope is gone.
  Recovery passes the compatibility gate and creates one fresh scope. Store openings and real scopes retain their admission domain/epoch, so recovery cannot revive a result from before an account change. The installation's consent and onboarding state remain intact.
  A second lockout also retires a replacement scope while its recovery launch is still draining.
  The [lockout model](../Specifications/CompatibilityLockout/README.md) checks admission and retirement ordering, including this repeated-lockout case.
  New installations can choose recording before opening history. Established viewers cannot enable recording from the lockout screen. Demo has no lockout bypass; injected no-op scope events and installation-owned permission keep its simulated recording out of CloudKit publication.
  `InstallationLocation` exists before history, buffers launch events, and shares the real source with bootstrap assembly. It releases that source after retirement; the next scope gets a fresh stream.

Configured Development builds keep **App Updates** first in Settings, including local and current builds.
When data compatibility requires a newer build, those builds also offer **App Updates** while history is locked.
Local builds can browse remote builds without an automatic update badge.
**Other Builds** opens the shared Main/PR browser and retained build history.
The screen shows the
installed channel, last check, incoming commits, and a direct iOS install action for the displayed build.
InstallerKit’s `UpdateModel` mirrors its shared update service.
InstallerKitUI's `AppUpdatesView` renders the shared native page, including signed build metadata and explicit missing-history states.
WhereUI supplies the app name, selected icon, subtitle, and Settings search anchors.
`MainTabs` checks on foreground
entry and badges the Settings tab when an update needs attention.
Manual checks retry immediately; errors retain the last successful result.
An automatic check that can reuse Core's cache preserves an active manual check and its loading state.
Demo mode hides this surface and performs no update checks.


`MainTabs` owns the report and its tab selection. Locations, Year, and Settings own
presentation state above adaptive layout branches. Their paths, search, and sheets
remain local to those screens. Locations flight reviews and planning editors use sheets that stay mounted through resizing.

An explicit BroadwayUI restoration scope retains each pane's native `ScrollPosition`.
Entries use the view type and a typed role; region/year changes replace the current
entry. There is no historical cache, persistence, or pixel-offset restoration.
The detail calendar retains typed month and forecast targets with their alignment.
Overview has a separate local position and does not replace the detail anchor.
`CalendarModel` interprets available months and accesses existing zoom preferences.
View-owned helpers handle mode, gestures, rejection feedback, and transition geometry.
A report-year change waits for matching data before positioning. Stale visibility callbacks cannot replace the new year's anchor.
Calendar sections and day rows measure eagerly so offscreen estimates cannot move a restored month.
The timeline keeps its pinned overview outside the scrolling rows; large text places it in the content flow.
Timeline stays also measure eagerly so resizing cannot shift the content origin.
Timeline anchors refer to displayed stays, flights, or the estimate. The timeline opens at the estimate when available, below the recorded rows through today and any directly joined planned segment. Later rows continue underneath.
Switching between the calendar and timeline restores each view independently.
When switching between the compact overview and the pinned year ribbon, recorded
days fold into short strips inside each fully visible month. The months
follow one another into the ribbon. Once the dates line up, the ribbon compresses
and springs back in height. Switching back retraces the fold into weeks.
Shared days keep their lanes, blank dates keep their width and
planned dates stay on the calendar. A second tap, scrolling or a layout change
discards the drawing. Detail, separated ribbons and Reduce Motion use the crossfade alone.

On a wide window, Locations shows cards beside the selected region's calendar.
The detail pane shows an empty state until a region is selected.
Tap the selected card again to clear the detail pane. Calendars grow into view
and shrink away as the selection changes. Reduce Motion uses a crossfade.
One region-outline background spans both Locations panes and follows the selected year's visits.
When Locations displays both panes, only browsing shows the estimate card.
In compact layouts, the region calendar carries its own patterned paper through the card zoom.
It retains its estimate card in detail and overview.
Planned-day markings and summaries remain in every layout. Other calendars retain their estimate card.
Your Year uses one navigation stack and the bottom calendar/timeline selector at every window size.
Its calendar and timeline share the same selected-year background as Locations.
Settings uses native list and detail navigation.
Settings keeps its native search field visible in the navigation drawer across compact and split layouts.
Settings scrolls to a search result once the form has content and its data is ready.
Choosing another result on the same detail page scrolls to and highlights the new row.
Narrow windows and accessibility text sizes use one pane. When both Locations panes are visible,
the selected card has an outline in its region color, darker in light mode and lighter in dark mode.
Theme choices stack when the available pane cannot fit two readable card specimens.

`AdaptivePaneGeometry` reads independent edge insets and the system's reserved regions.
`AdaptivePaneArrangement` combines that geometry with the stylesheet's pane limits.
Locations keeps the browse and detail columns side by side in one navigation stack.
On a flat display the browse column uses its minimum width. In book posture each
column fills its side of the fold, with the system's fold margins between them.
In tabletop posture the columns share the width equally when their minimum widths allow it. Narrow layouts use
native compact navigation. Both layouts reuse the same region cards and calendar
and retain their selection and scroll positions through resizing.
The adapter uses measured container geometry.

Locations shows one initial loading or failure surface before a report arrives.
In the expanded layout, card shadows can extend beyond the browse column.
Shared planning and review actions appear once in the navigation toolbar.
Compact navigation keeps those actions on the visible screen.
The host supplies Calendar's typed restoration role.
Timeline restores its own typed row IDs independently.
Settings uses native split navigation and the stylesheet's compact-layout policy.

Planning sheets remain above changing containers, with one owner per destination.
The welcome and developer overlays share the geometry adapter to find clear space.
The DEBUG **Device Layout Lab** retains one production demo scene while switching
between iPhone SE, iPhone 17, Pro Max, iPad mini, 11-inch and 13-inch iPad profiles,
and all Duo poses. Ordinary profiles support portrait and landscape. Reset Demo
creates a fresh world without changing the selected layout. A centered, illustrative
bezel surrounds the synthetic screen without changing its dimensions or traits.
Loading and error content stays inside this frame.
The lab remains outside the developer tool's navigation stack because an ancestor
stack suppresses the embedded app's navigation content. Its layout picker and Reset
remain in the lab header. Embedded demo tools leave dismissal to their containing tool.

`SnapshotConfiguration.DeviceProfile` supplies ordinary device dimensions and
traits; `DuoPose` supplies fold geometry. Device safe areas and size classes are
explicit synthetic fixtures. These controls do not change the host device or
establish native keyboard, system-bar, or folding fidelity.

Synthetic poses come from `SnapshotConfiguration.DuoPose`; see the measurement provenance in [SnapshotKit](../../Shared/SnapshotKit/README.md). Native runtime geometry validation remains pending.
Viewport shell captures supplement full-content captures of the shared scrolling panes.
Views apply their initial position once the corresponding content is ready.
Synthetic layouts do not validate system bars, camera activation, or physical folding. Those require native-device checks.
The reusable panes also support iPad layouts. There is no HomeView target.

- **`RootView`** — the app root: the typed launch plan (via
  [`LifecycleKit`](../../Shared/LifecycleKit), rendered by
  [`LifecycleKitUI`](../../Shared/LifecycleKitUI)'s container) gated in front of
  `MainTabs`, the Liquid Glass tab bar with Locations, Your Year, and Settings. Resolve is
  a Locations toolbar button, and the data screens (attachments, logged days, regions) sit in the
  Settings list. **Alerts** holds notification choices. **Data resolution** follows Alerts and contains the drift threshold and manual issue scan.
  **Data** and **Privacy & Diagnostics** sit directly above **Explore Features**, which starts with Your Places & Your Year
  and Recording & Devices. These guides explain cards, Elsewhere, calendars,
  Timeline, welcomes, automatic recording, and manual entries.
  Privacy & Backups explains effective diagnostics choices, archive export,
  and onboarding-only restore. Its links respect demo availability.
  The group also demonstrates all five Siri/Shortcuts intents as example conversations, demonstrates tracked-region
  results in Spotlight, and renders every supported
  widget family on miniature Home Screen and Lock Screen surfaces. A Share &
  Evidence walkthrough also reveals the system Share-sheet extension and links
  into the saved attachment archive. Insights & Accuracy introduces the
  automatic issue detectors, correction flows, and notification choices without
  running a scan merely to render the gallery. Estimated Time & Planning explains the live annual projection with a
  worked pace-and-plan calculation, production Timeline rows, and planned stays.
  When estimates are Off, the gallery retains explanatory forecast examples in
  grayscale while live planning remains disabled. It also explains why
  overlapping travel days do not sum neatly to one year.
  Both Timeline galleries use `PresenceTimelineList` with its `.excerpt` presentation.
  This presentation shows the last two recorded journey items without scrolling or editing controls.
  The full Timeline and excerpts share row rendering, rail continuity, and planned-stay joins.
  These galleries use a shared marketing header, quiet patterned backdrop, and
  staged entrance that resolves immediately for Reduce Motion and snapshot
  capture. Once the selected report has 14 recorded days, the Siri, Spotlight,
  and widget examples use its real regions, counts, and dates. Evidence uses
  the latest available attachment, or a labeled example when none is available.
  Sparse reports keep the illustrative Siri copy and empty widget state.
  **Data** shows whether the current session uses iCloud above the backup and erase controls.
  **iCloud Sync Status** follows Privacy & Diagnostics. It checks account availability when
  opened and on foreground entry. A local-only build skips the account check. A cloud build
  can show an available account while the open store still keeps changes on this device.
  The download and upload rows follow the latest attempt in each direction for this opening
  of the store. A completed transfer says nothing about whether a particular edit arrived.
  Closing Settings leaves observation running. Retiring the session clears the results.
  The read-only row and privacy card reflect the account admitted when the store opened.
  An enabled row does not tell you whether a particular upload has finished. Data is
  followed by a persisted **Privacy & Diagnostics** screen for crash reports,
  redacted session replay, remote-log threshold, and a Debug-only personal-data switch.
  This switch grants an explicit set of independent export controls and preserves consumer-defined grants.
  Local-only fields and attachment contents remain excluded.
  Data, Privacy & Diagnostics, and About lead with the same full-width, flat
  passport-style privacy statement. It keeps the location promise separate
  from icon-led rows that explain the purpose and scope of each active reporting
  channel. On About and Data, each row links to Privacy & Diagnostics with an
  in-row chevron. The rows are static on the Privacy & Diagnostics screen.
  These rows come from the process's effective reporting state,
  so next-launch choices do not rewrite the promise early. `AboutSettingsView`
  is the last Settings block —
  build identity, the app's generated attribution report (linked libraries and
  development tools as separate sections), and bundled-data provenance, each
  vended by whoever owns it rather than listed in the view. It renders an
  explicit "no report" state, since only the app bundle carries one, and ends
  with a flat, single-ink passport stamp linking to the project's public source
  on GitHub.
  `MainTabs` is built from the `WhereSession` the launch's `.ready` carries. Its first
  visible reveal is covered by the launch splash for the stylesheet's minimum
  duration even when a headless-ready launch completes foreground promotion
  between SwiftUI renders. The tabs warm beneath it. Later foreground resumes do
  not replay it. Leaving before the first reveal keeps that reveal owed. Returning
  shows the full splash instead of expiring it offscreen. The app injects its
  launch-built model and runner. Previews and hosted tests supply their own.
- **Developer tools** — DEBUG-only logging, span, region-map, Flyover, forced-crash,
  and next-launch Inspector/demo controls. The demo sheet selects which Resolve
  issue categories appear in a one-shot, in-memory launch. Forced crashes cover Swift traps, Objective-C
  exceptions, abort signals, and invalid memory access so crash reporters can be
  checked end to end. The global launcher's next-launch controls only update
  `WhereDeveloperLaunchController`. The current regular runtime continues until the
  developer relaunches. The Logs destination is always present. Before its
  durable store is ready it reports whether the open is still running,
  unavailable, or failed with the actual error.
  **Onboarding Preview** opens the production flow in a full-screen cover with
  a fresh in-memory model, preferences, installation identity, and store.
  It shows the location step without asking for system permission, then uses
  demo's scripted location and no-op system collaborators. Finishing or
  choosing Demo shows the completion welcome, then reveals the existing app.
  Close cancels pending setup or demo work before releasing the preview scope.
- **App icons** — `AppIcons.json` catalogs asset names, while the host injects
  the current audience's primary asset at `RootView`. The picker maps that one
  asset to UIKit's `nil` primary-icon value and treats every other catalogued
  asset as an alternate, so primary status may differ by build audience.
  The Settings detail stack shares one icon selection across Personalization
  and Appearance. Changing it in either picker updates the gallery preview.
- **`WhereLaunch`** — the launch, reset, and exit-demo plans themselves. Every
  step declares a budget (`BudgetedLaunchStep`) and joins the
  plan through `.measured()`, so each run is one Periscope span named after
  the step (`step(resolve-scope)`) that warns while it overruns its budget — 
  the launch's cost breaks down per step instead of arriving as one slow
  splash. The onboarding and compatibility gates are unmeasured while they wait for recovery or user input.
- **`WhereScope`** — what the app is logged in *to*: one open store's
  `WhereServices`, the `WherePreferences` driving it, and the durable log store
  they record into, created whole and never reconfigured. `WhereModel` owns
  which scope is active. `WhereSession` is built from one, so a logged-in
  surface can't read one world's store against another's preferences. Two
  kinds, both reached through `WhereModel`: the real one opens the app's single
  on-disk store, and `makeDemoScope()` builds a seeded in-memory world that
  leaves nothing behind. Its log sink is registered on an **injected**
  `Periscope` — and only while `WhereModel` says the scope is active — with
  routing modelled as one state (`pending` / `routing` / `idle` / `failed`), so
  a store that finishes opening while the scope is shadowed is remembered rather
  than routed into. `WhereModel.logStoreState` mirrors the active scope's
  asynchronous bring-up for direct SwiftUI observation. When the durable store
  opens, its bring-up is spanned (`openLogStore`) and history is trimmed with
  `LogHistoryPruner` (a 100-day window *and* a 50k-event ceiling, so the store is
  bounded however heavily the device logs).
- **`WhereModel`** — app-level state that outlives any one scope: the backed-up
  onboarding flag, the separately injected non-backed-up installation
  recording context (including stable first-profile/policy timestamps), the
  typed startup ownership (preparing, opening, open, running, retiring, or locked), and the lifecycle intents
  (`activate(scope:)`, `startSession(scope:)` — which
  *returns* the session the launch's `start-session` step threads onward —
  `endSession()`, `resetPreferences()`). Scope/session access derives from startup state; a shared opening has an identity and every waiter rechecks admission. Retirement is terminal and drains services, observers, onboarding completion when interrupted by lockout, and the scope-retaining log-open task.
- **`WhereSession`** — the always-on coordinator: tracking + location
  authorization state and the intents that drive them (`requestPermission()`,
  per-device recording changes, `startTracking()` / `stopTracking()`,
  `refreshWidgetSnapshot()`). It holds no presentation state of its own.
- **Scope-tiered models** — scene-scoped **`YearReportModel`** (the selected
  year's `YearReportDetails`, its `LoadState`, manual-day edit intents, and the shared
  **`LocationForecastModel`** itinerary and Home-assumption mirror, and
  **`ElsewhereModel`** catalog resolution and optional place labels), plus
  view-scoped **`ResolveModel`** (data-issue triage), **`BackupModel`**
  (Data destination export progress and failures),
  **`RemindersSettingsModel`** (Alerts destination notification choices),
  process-scoped **`DiagnosticReportingSettingsModel`** (saved versus effective
  launch channels and revisioned live log-policy application),
  **`DevicesSettingsModel`** (installation-local recording choice plus synced names, advisory
  status, and irreversible removal), plus **`OnboardingFlowModel`** (first-run phase, restore,
  demo, and completion orchestration) and **`OnboardingImportRecoveryModel`** (the sidecar/store
  recovery handshake after an interrupted onboarding import), and
  **`LocationCardsPresentationModel`** (the last primary-card counts and order
  the user saw), and **`LocationWelcomeModel`** (the `MainTabs`-owned,
  preference-gated current-region acquisition, recovery, welcome, and persisted
  acknowledgement state machine). The Location model holds saved values until the card surface
  is visible and unobscured, holds them there for another half second, then
  advances every changed number and any live two-card reversal in one animated
  beat, adding one light haptic. Decreases, first visits, hidden updates, and
  newly appearing cards stay spatially quiet. Each model orchestrates Core
  services or presentation state.
  None reimplements Core rules.

`DataSettingsView` owns the backup share sheet and error alert outside its `Form` sections.
`BackupSettingsSection` shows export progress and forwards the export action to that screen.
Leaving Data Settings cancels its export request. Reopening Data lets the user export again.
The session applies saved notification choices in order per notification family, independently of the Alerts destination.
The Home picker owns its search and selection state. A stay editor owns its draft for one sheet,
including nested navigation and layout changes. Privacy & Diagnostics owns its personal-data
confirmation, and the process reporting model applies and discloses the resulting policy.

### Flight status and GPS corrections

Locations shows a quiet notice for this installation's recent flight evidence.
Settings → Data Resolution → Flight banner duration controls how long the notice
stays visible after the flight's last observation. The device-local default is 24 hours.
The flight banner places the plane between two region pills. They show postal
abbreviations or country codes, with full names for VoiceOver. A question mark
holds the place of a missing endpoint. If neither endpoint is known, only the
plane and its dashed path appear. The repeating Locations pattern uses the same
known regions. Standard uses Liquid Glass and Flat uses matte paper.
Reduce Transparency hides the print.
The plane flies in on first appearance and flies out as the notice leaves.
An updated reading for the same flight keeps the plane in place. Reduce Motion
removes the plane travel and the card's lift and scale.
Resolve groups flight reviews by month, with the newest month and review days first.
Pending and completed rows show the route beside the date when it fits, with
the status below. Opening the row shows the full explanation on Flight Day.
Pending and completed reviews do not count as actionable issues. Historical device
labels use the latest saved name, including after device removal.
Reviews show flight evidence and the exact sample edits. Device labels appear
above the banners only when the review includes another device or legacy data.
Apply includes only flights with positive ground confirmation.
Uncertain arrival timing permits exclusions only for independently supported airborne points.
Completed flights remain correctable when another flight on the same day is pending.
Each banner shows its flight's progress. Applying or dismissing the proposal retains pending flight information.
Manual day editing stays available.
The recorded-point list explains flight evidence and uncertain endpoints.
Each point includes a map centered on its recorded coordinate and a text coordinate label.
An actionable row is one button and one VoiceOver element. Its map preview does not intercept the row action.
For completed flights, the user can include one GPS point in the flight or restore its GPS attribution.
Both actions require confirmation and retain the original recording. A changed review requires a new decision.

`YearReportModel` publishes one `DataIssueScanResult` for the banner, list,
badge, and open detail. Committed raw GPS writes refresh it even when region
totals do not change. Foreground-only deadlines update stale notices and expire
the Locations banner at the selected duration. Historical reviews remain accessible.
`ResolveModel` receives a `ResolutionSource`. The scene supplies its `YearReportModel`.
Standalone consumers use `ScannerResolutionSource`; previews supply a synchronous fixture
through the same protocol. Product models have no preview-mode refresh branches.

The All clear seal presses once when an edit submitted from this Resolve sheet succeeds
and the next distinct scan has no issues or reviews. A remaining review or a failure
disqualifies the edit at publication, even if a later sync clears the list before the next
redraw. The seal waits for the visible empty screen after a detail closes. Opening an
empty list, reopening the sheet and passive updates stay quiet.

`FlightReviewPresentation` prepares map geometry and edit lookups once per review.
It also prepares unique point rows, individual point maps, inference explanations, and point correction actions.
The map preserves corrected GPS observations and separates device tracks.
Rendering uses at most 250 markers and 2,048 coordinates per device route, retaining both route endpoints.
The full evidence and edit list remain available. Snapshot capture replaces remote map tiles with a deterministic substrate.

`FlightReviewModel` submits reviewed proposals to Core and keeps a changed
proposal on screen for review instead of reporting a stale Apply as success.
Reset to GPS restores both manual and sample attribution through the existing
journal intent.

### Reusable views & styling

- **`ObservableHostingView`** — give it a factory for an observable model and a
  view builder that receives the model. The factory runs when the host mounts,
  and the model is retained for that SwiftUI view identity. A changed factory
  keeps the existing model. Use a new identity when the input calls for a fresh
  model, and keep edits that span screens in their owning flow.
  See the [usage example](Sources/Shared/ObservableHostingView.swift).

- **`RegionWelcomeCard`** — an app-wide overlay over the selected tab. The page tips into view
  as the border prints clockwise and the region watermark springs into place. The greeting
  flips into view letter by letter using the localized title's native text layout.
  The arrival stamp carries the region's emoji and symbol. On impact, tiny silhouettes
  of the region scatter in its ink color, with a brief foil glint on Standard.
  Tapping the round stamp replays just the burst. Reduce Motion leaves the stamp static.
  The page tilts away on dismissal. The scrim fades independently.
  Reduce Motion shows the finished page and uses a short fade for both layers.
  In **Settings → Regions**, **Region welcome cards** offers **All regions**, **My regions** and **None**.
  Done applies the scope with any tracked-region edits. Debug builds include **Reset Welcome Card** beside the picker.
  A confirmed stop in a named untracked region advances the trip history under My regions, so a return to a tracked region can show a card.
  **Settings → Alerts → Arrival notifications** is off by default. Enabling it requests notification permission.
  Choosing **None** in Regions disables the switch and keeps its saved position. Choosing **All regions** or **My regions** makes it available again.
  With permission, Where can send a background welcome for the same confirmed stop. The next foreground visit can still show the card.
  The first confirmed stop on a fresh installation establishes a quiet baseline. All regions includes every confidently identified catalog destination.
  The app requests one bounded fix on foreground entry and rechecks a pending card’s destination. The active scene also listens for newly confirmed stops.
  Denied or restricted access and disabled Precise Location remain actionable in the tab-bar accessory. Transient or low-confidence failures disappear.

- **Onboarding presentation** uses `WhereStylesheet.onboarding` for shared headings,
  actions, and paper color. The page background shares the Locations and Elsewhere
  region grid. A Canadian locale region shows all 13 provinces and territories.
  Other locales show the 50 US states. Reduce Transparency hides the grid.
  Every setup step anchors its primary and
  secondary actions in one vertical stack in a shared safe-area footer.
  The region cards, year ribbon, and privacy passport sit directly on the page
  background. The cards and ribbon label their sample history. The privacy
  passport uses process-effective diagnostics.
  Artwork uses the root-injected region cache; illustrations do not open a store.
  The picker and customization editor retain their Settings presentation.
  Successful setup and Demo entry show **Welcome to Where** through the shared
  launch artwork. The destination warms behind the cover. Once the destination
  is ready and the scene is active, the welcome stays for at least 1.5 seconds
  before a 0.6-second startup-style zoom reveal. Reduce Motion uses a crossfade.
  An interrupted hold or reveal starts a fresh visible hold on return.
  A launch failure removes the cover so the failure remains actionable.
  The developer preview uses the same presentation, then dismisses without
  an additional sheet animation. It never starts a session for the demo.
- **`OnboardingView` / `OnboardingFlowModel`** — the rendered first-run flow and its view-scoped
  observable coordinator, registered for the launch's
  `OnboardingGate` and handed its `LifecycleGateHandle`. The gate follows the
  side-effect-free demo preflight and precedes every world-building step, so
  setup opens with a paged intro and theme selection. Ordinary setup checks for
  saved region rows before presenting the picker. Any saved row, even a region
  this build cannot display, skips selection and customization. With an empty
  history the owner can pick and style up to five regions or continue without
  making a selection. A failed read or timeout offers Retry. The installation
  still needs its own name and automatic-recording choice. Setup suggests the model name and uses the hardware identifier
  for unknown models. A custom name can be changed or cleared later in Devices.
  After compatibility verification, region and recording discovery share one
  dormant store. A mirrored store waits for a matching import before either read.
  If the first recorder must confirm before the account version can advance,
  setup defers the region check until that local choice and permission review. A phone recommends On only when no
  other installation recently reported recording. Tablets, other devices, and explicit rejoins
  recommend Off. A restored device can inherit the backed-up onboarding flag but
  not the installation sidecar, so it skips straight to the recording page.
  With recording enabled, a separate page explains why Where needs Always access.
  Setup skips it when Always is already granted. Denied or restricted access goes
  straight to guidance about Settings. Otherwise, Continue requests permission.
  The system can defer the Always prompt, so Where waits for a separate tap to
  finish setup or start the restore. Finishing logs in to the real scope. The
  app promotes that same store into its one real scope. Finish rechecks the
  account, store and history before saving. First choices are conditional on the
  list still being empty inside the write transaction. Late arrivals prompt a
  fresh read. A failed save keeps the draft for Retry. The intro also offers **Restore from
  a backup**, which skips the manual pick/customize steps, verifies this
  installation's recording choice, then opens the store and imports the backup
  after asking whether to **Merge** (recommended, preserving existing data) or
  **Replace** (destructive, starting from the backup), and **Explore a demo**,
  which builds a throwaway in-memory world behind a captioned launch splash and
  enters it. During a restore, the screen shows the percentage of archive records
  written. Opening the backup and finishing the transaction show indeterminate progress.
  Once an onboarding import commits, its summary is retained and
  a two-phase marker remains in the backup-excluded sidecar until onboarding is
  acknowledged. A terminal tombstone remains after recovery is cleared so a
  cold launch can repair an onboarding preference that had not reached disk,
  but never offer the same archive for import again. Every cold launch resolves
  that onboarding marker before handing services to App Intents or registering
  the recording device, so Replace cleanup finishes before GPS can reopen or
  drain an obsolete outbox. `OnboardingImportRecoveryModel` owns that reconciliation rather than
  the process-wide `WhereModel`. Settings offers export only.
- **Primary-region setup** uses `RegionPickerView` to choose regions and
  `RegionCustomizationSteps` to visit their appearance editors in selection order.
  Onboarding supplies footer actions and a regional background. The standalone editor uses toolbar actions.
  Each picker visit owns a fresh `RegionPickerModel`. The onboarding flow and the Settings
  sheet each retain a `PrimaryRegionDraft` for edits across screens. The `RegionsSettingsView`
  screen opens on selected regions and edits one appearance at a time. It uses the shared
  picker for membership changes. Picking a region moves its row to the top of the list,
  newest first. Tap a selected row to remove it. If a backup merge brings the total above
  five, the latest five appear at the top and the other saved regions stay checked in the list.
  Browse US and Canadian subdivisions and the Europe group. Search by name, postal abbreviation or country code. Exact postal matches come first. Settings also offers shortcuts
  for regions used in the selected year.
- **Picker icons** draw the card stamp silhouette in white on a rounded square in the
  region color. Primary setup uses the current draft color. Planning, manual logging
  and corrections use the saved color. Both appearances use the light palette behind
  the white artwork. Increase Contrast darkens the background. The tiles share their
  proportions with Settings and grow with Dynamic Type up to 48 points.
  Hawaii focuses on the main islands at row size.
  The row keeps its name and selection semantics
  while the shared cache loads the path. A mounted row can read a finished path immediately.
  Only the path dictionary lookup and insertion take a lock. Geometry work stays on the cache actor.
  Other keeps its compass. Custom emoji still apply
  outside these pickers. About links to the European data and license. The interactive boundary viewer has its own link.
- **`DevicesSettingsView`** — Settings’ installation rows for local recording choice, synced
  nicknames, advisory activity/permission status, and irreversible removal. Only the current row
  can toggle recording. The toggle submits the edit immediately so leaving the page
  before the next render cannot drop it. Refreshes preserve a pending recording choice.
  Remote rows can be renamed or removed while preserving their earlier
  history. The current row can open Settings.app to promote location access even while recording is
  off. Settings badges when the current phone is the expected recorder (no other installation
  recently reported recording) but has both automatic recording and Always location access disabled.
  The user can acknowledge that occurrence, and a later recovery then regression starts a new warning
  generation.
- **Widget views** — the [shared renderers](../WhereWidgetUI) the **WhereWidgets** extension draws
  with: `TodayWidgetView`, `YearTotalsWidgetView`, and the accessory family
  (`TodayInlineAccessoryView`, `TodayCircularAccessoryView`,
  `YearTotalsRectangularAccessoryView`). Each takes a `WidgetSnapshot` and
  exposes one explicit accessibility label/value pair rather than its visual
  rows as separate elements. `WidgetCompatibilityView` provides history-free
  Open Where guidance for blocked home-screen and accessory entries. The app's
  compatibility monitor reports initial access, withdrawal, and recovery so the
  runtime can request a timeline reload without a live store.
- **`RegionStyle` / `RegionStyleResolver`** — a region's typed `SFSymbol`, emoji, and
  tint, shared across cards, calendar dots, and timelines. Views resolve it from
  `@Environment(\.regionStyles)` (`regionStyles.style(for: region)`), seeded by
  the app root from `WhereSession`, the widget root from `WidgetSnapshot`,
  and the App Intents root from its services,
  falling back to a deterministic default from `RegionAppearanceCatalog`.
- **Feature discovery galleries** — Settings markets Siri/Spotlight, widgets,
  evidence, private insights, data accuracy, and personalization with shared
  patterned chrome and Reduce Motion-aware staged reveals. The examples reuse
  already-loaded user data when it is representative and link to the existing
  feature surfaces for any action. Gallery rows and Forms have separate view
  boundaries. These boundaries limit stack copies during navigation. The gallery
  view-size tests guard this constraint.
- **`whereBroadwayRoot()`** — seeds the selected `WhereTheme` and Broadway
  design-system context so descendants resolve the `WhereStylesheet` tokens (see [Design
  system](#design-system)). Applied by `RootView` and by each widget.
- **`RegionMapView`** — the developer region-map tool (also hosted standalone by
  the RegionViewer Mac Catalyst app).
- **Flyover** — a DEBUG-only all-screens browser reached from the developer
  launcher's accordion. It renders the app's screens on a zoomable navigation
  canvas or linear list, shows push/modal routes, switches global device and
  accessibility traits, and opens any frame in a live focused inspector.

## Installation

`WhereUI` is a local SPM library in this repo (`Where/WhereUI`). Add it to a
target's dependencies in [`Package.swift`](../../Package.swift):

```swift
.target(name: "YourTarget", dependencies: [.target(name: "WhereUI")])
```

## Quick start

The app target is deliberately tiny. It selects one application runtime, then
forwards process launch, aggregate scene activity, and root presentation:

```swift
import SwiftUI
import WhereUI

@main
struct WhereApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            appDelegate.runtime.makeRootView()
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            appDelegate.runtime.scenePhaseChanged(phase)
        }
    }
}
```

The regular runtime owns the model and launch runner. The DEBUG Inspector
runtime supplies an entirely separate root. `RootView` applies
`whereEnvironment(_:)` itself, so a host doesn't wrap it. Previews and UI tests explicitly pass their fixture model and launcher and start the fixture runner themselves. The host supplies the compatibility and installation-location owners, the remote logging updater to `WhereModel`, and the App Intents handoff to `WhereLaunch.makeLauncher`. The DEBUG testing SPI exposes `WhereModel.forTesting` and `WhereLaunch.makeLauncherForTesting` for isolated previews and tests. `RootView` receives the assembled model and runner.

The shared environment modifier also seeds the Broadway root. Its typed
`WhereEnvironment.app` context requires the model, optional updater, and DEBUG
developer dependencies. The session, demo status, theme, and region styles come
from that model. Model changes update the mounted tree, including session
replacement and logout. This replaces the standalone `demoMode(of:)` modifier.

Onboarding preview and Flyover use `WhereEnvironment.isolated(model:session:)`.
The session argument is required: onboarding passes `nil`; Flyover passes its
sibling session. Both replace the inherited model, session, and style root,
enable demo UI restrictions, and clear inherited updates, log inspector,
next-launch controller, and card designer state. The host's installed app icon
identity remains available. This wiring does not create services; each host
still owns its in-memory world.

## Design system

Appearance tokens — geometry, fonts, colors, motion — live in one place,
`WhereStylesheet`, a Broadway `BStylesheet` resolved from the environment. Views
read it with `@Environment(\.stylesheet)`. Off the `View` tree (layout helpers,
tests) code uses `WhereStylesheet.default`. The active sheet is seeded by
`whereBroadwayRoot()` in the app and App Intents snippets. The widgets use their
own compact stylesheet under `whereWidgetRoot()`.
The rules for what may and may not live in the sheet are in
[`AGENTS.md`](Sources/Shared/AGENTS.md#design-system--wherestylesheet).

### Content width

Use `.whereScreenRoot()` for an ordinary vertical scrolling screen. It supplies one scroll view, standard padding, and a centered content column.
An omitted width inherits the surrounding policy. An explicit argument overrides that policy for the screen.

```swift
content.whereScreenRoot()
content.whereScreenRoot(.wide)
content.whereScreenRoot(padding: .none)
```

`WhereContentPadding` supports `.standard`, `.none`, and `.custom(EdgeInsets)`.
Standard padding comes from `WhereStylesheet.contentRoot.standardPadding`. Padding counts toward the width limit.
`WhereScreenRoot { content }` uses the same implementation.
Simple screen types can conform to `WhereScreen` and supply `content` instead of `body`.
Its optional `contentWidth` and `contentPadding` properties customize the defaults.

Apply `.whereFormRoot()` directly to a native `Form` or `List`.
It adds centered safe-area gutters while retaining the full viewport, scroll indicators, and section styling.
The system's own margins and row padding remain inside the width limit. Narrow containers and `.fluid` receive no extra gutters.
Keep presentation modifiers outside this adapter.

At a navigation or sheet destination, use `.whereScreenBoundary()` to start an independent root scope.
The boundary preserves the inherited width. It must not separate roots within one scrolling surface.
Nested screen roots assert in debug builds and pass content through without another scroller or padding in release builds.

Apply `.whereContentRoot()` to padded content inside a scroll view. The modifier centers the content and limits its width to 600 points.
The scroll view, its background, and native navigation retain the available width.

```swift
ScrollView {
    VStack {
        // Screen content
    }
    .padding()
    .whereContentRoot()
}
.whereContentWidth(.wide)
```

`.whereContentWidth(_:)` selects an inherited policy for descendant content roots. It does not size the modified view.
The nearest ancestor override wins. Each root also respects the width available from its parent.

| Policy | Maximum width, including existing padding |
| --- | --- |
| `.regular` (default) | 600 points |
| `.wide` | 900 points |
| `.fluid` | Available width |

`WhereStylesheet.contentRoot` owns the limits. They stay fixed across themes and text sizes.
The root modifier adds no padding, scrolling, clipping, or height limit. Apply it separately to pinned headers that must align with scrolling content.
Nested roots assert in debug builds. In release builds, an inner root passes its content through, so only the outer root controls layout.
Sibling roots remain independent. Width overrides can be nested without adding another root.

Calendar, Elsewhere, Locations cards and states, and the full Timeline use regular width.
Timeline's pinned ribbon uses the same limit as its rows. Calendar measures its full-width content anchor outside the modifier to preserve zoom offsets.
The Settings list and selected preference pages, Explore Features, onboarding, region editors, and license text also use these roots.
Native preference pages keep their Form/List containers. License text and the region appearance editor use `WhereScreen`.
The editor applies swatches directly to the draft. Only its card preview spreads the new ink from the measured stamp. The glyph headings reuse the arrival seal artwork without triggering an arrival, replay, or extra tilt observation.

### Using tokens

For a component with more than one look, resolve the variant once: vend a
resolved sub-spec and read it into a single property rather than branching
through the body. `RegionSummaryCard` reads `stylesheet.card[variant]` into a
`card` so its render is straight-line, with no `compact ? … : …` scattered
across ~30 values.

### Adding tokens — per-component style groups

Group a component's whole appearance into one nested `Equatable` struct
instead of adding loose properties to the top level. The stored properties
declared at the top of `WhereStylesheet` are the live list of groups. Two are
worth copying as templates: `CardStyles` (a variant axis behind a `subscript`)
and `CalendarStyle` (nested sub-parts). To add one:

1. Define the struct in a `WhereStylesheet` extension with a doc comment
   saying which component it styles and any invariants. Nest further structs
   for sub-parts (e.g. `CalendarStyle.MonthStyle`, `AppIconStyle.PanelStyle`).
2. Give it a `static let standard` holding the fixed geometry, and add a
   stored property on `WhereStylesheet` defaulted to it.
3. If a look varies (the `compact` card), model the axis as a `Variant` enum
   and expose a `subscript` on the styles struct so callers read one resolved
   spec.

Reach for a shared group only for genuinely cross-component values: the
generic point scale on `Spacing`, one-off element sizes on `Size`, app-wide
colors not owned by a single component on `Palette`, the few bespoke display
faces on `Typography`, and animation tokens on `Motion`.

### Trait-aware tokens

The stylesheet resolves trait-driven appearance in `init(context:)`. Views
consume component styles such as `locationForecast.header.layout`. They do
not read Dynamic Type to select an arrangement. The slice also selects copy
length, coordinated spacing, icon colors, and motion.

Keep semantic fonts and system colors. For authored dimensions that scale,
`BScaledDimension` uses system font metrics with the slice's explicit
content-size category. Its hosted test compares the result with `@ScaledMetric`.

Keep available width, measured chrome, and `ViewThatFits` in the layout layer.
Those values are unavailable during slicing. User-edited preview state and live
designer drafts also remain runtime inputs. Each direct trait read documents
its exception. Capture-time motion stays in `MotionIsStatic`.

`launch.reveal` stores an `Equatable` policy and constructs its transition on
access. `RootView` resolves that policy beneath its own Broadway root. A
non-`Equatable` rendering type does not require a direct trait read.

For styled subtrees, pair scoped SwiftUI appearance overrides with Broadway
trait overrides. This keeps semantic text, assets, and resolved component
styles consistent. The developer HUD and widget examples show content-size
overrides; the app-icon preview shows a mode override.

### Per-region styling

`RegionStyle` is data-driven and resolved through the environment: views read
`@Environment(\.regionStyles)` (a `RegionStyleResolver`) and call
`regionStyles.style(for: region)`. The resolver is seeded by
`whereBroadwayRoot(theme:regionStyles:)`: the app passes `WhereSession`'s live
resolver (updated on launch + `changes()`), and App Intents snippets pass one from their services. The widget root builds
its resolver from the published `WidgetSnapshot`. The
default empty resolver yields the fallback looks
(`RegionAppearanceCatalog.defaultAppearance(for:)`) for previews and the
region-map viewer. The catalog also owns the selectable color/emoji/symbol
option lists the picker shows.

Automatic colors use a fixed FNV-1a hash of the permanent region ID across the
selectable palette. The assignment does not depend on language, visit count, or
card order. Cards, map pins, and customization defaults share that assignment.
User-picked appearances and the original bespoke defaults take precedence.

`WhereTheme` is the device-local presentation identity. Standard uses Liquid
Glass and reflective artwork. Flat uses opaque, strongly colored paper with
printed edges and neutral drop shadows. It keeps the passport artwork and
omits sheen, luminous glows, and GPS-dot halos. The welcome, Elsewhere, privacy,
and estimate surfaces share this finish. System chrome stays native.

Theme assembly starts with Standard defaults, resolves shared traits, then applies
`WhereThemeOverrides`. Standard supplies empty overrides. `WhereFlatTheme` owns
Flat's values and resolves them against the adjusted base. Its `BModeVarying`
values keep light and dark choices together. Accessibility decisions stay explicit
in the resolver.

Overrides are `Equatable` values grouped by component. Omitted fields inherit the
base, while explicit zero values disable effects. Application assigns only the
specified fields. Views continue to consume complete component styles, and live
Card Designer drafts compose over those styles.

New custom components support both themes through their resolved styles.
The [module rules](AGENTS.md) define surface treatments and required snapshot coverage.

Flat adjusts region text colors for contrast against its opaque fills.
The palette test covers every selectable region color in light and dark modes.

Flat retains the persisted `alternate` raw value. Onboarding previews before
commit. Appearance Settings persists immediately. Widgets and snippets
receive the same identity through their cross-process snapshots. Their existing
lightweight content and system backgrounds stay unchanged.

Both `RegionSummaryCard` sizes ask the root-owned `RegionOutlinePathCache` for
region artwork. The watermark uses a medium path, and the stamp seal uses a
small path. A separate micro path is repeated as a tangent-aligned microprint
border around the card's inner perimeter. [RegionKit](../RegionKit/README.md#precomputed-artwork)
owns the resolutions. It reads one display file and uses its original frame from the catalog. Full detail and fallback use the original boundaries.
WhereUI builds a SwiftUI path and caches it alongside the matching projection. Compact cards share the watermark, stamp silhouette, and border
while retaining their smaller typography, spacing, and stamp size.
Elsewhere uses that compact geometry on white paper, with neutral dark
paper in dark mode. Silhouettes, stamps, and borders use the original region color
with the shared decorative opacities. Text uses a separate contrast adjustment.
Its cards omit annual progress bars. Compact primary specimens in theme pickers
and galleries retain the selected Locations theme. Elsewhere uses the shared
matte renderer in both themes. Flat supplies its outline and shadow and
preserves the white or neutral-dark fill.
Regions without geometry retain the symbol treatment. On primary and Elsewhere cards, recorded
fixes for the selected year are projected through that same geometry and
reduced to a clipped, static constellation of glowing pinpricks. Manually logged days add no invented
points. Elsewhere uses the same resolved coordinates as its day list and map.
Settings > Appearance can hide or restore these dots on both card types without
altering the recorded data. Security-print layers use normal compositing in
light mode. On glass, dark mode mixes the region tint 65% toward white and uses luminosity
blending, which keeps the ink legible without oversaturating it when interactive
glass illuminates. Reduce Transparency removes the constellation halos while
retaining the crisp centers.
Live tilt is observed only by the sheen overlay, so its 60 Hz updates do not
invalidate the card's text or Canvas artwork. Observation runs only while a
reflective surface is visible and active, with motion enabled. Standard's
Liquid Glass supplies its border. Flat supplies an explicit printed stroke.
The shared matte renderer owns fill, stroke, and shadow. It draws the translucent
outline fully outside the clipped surface, without changing layout or hit bounds.
Navigation zooms use the same resolved elevation. Card Designer drafts preserve
the selected finish without changing their saved format.

The Locations toolbar opens **Planned stays**. Each stay has an independent identity,
a destination, and inclusive arrival and last-day windows. Exact dates use one day
per boundary. Flexible dates use earliest and latest choices. Each date has one-day
controls. A new stay's last day follows the latest arrival until you edit the last day.
The editor shows nights and inclusive calendar days, with ranges for flexible dates.
The latest arrival cannot follow the earliest last day. Deletion requires confirmation.
Completed stays remain in the Past section.

When one stay ends on the exact day another begins, editing either date moves both.
The switch under each changed date names the affected destination. When an edit
moves that stay, its label is briefly underlined and the matching travel-day
airplane nudges earlier or later. Reduce Motion keeps the underline and updates
the duration immediately. Turn the switch off to leave that neighbor unchanged
for this edit. For future dates, a shared arrival and
last day between different destinations appears as a travel day. Other possible and
definite overlaps show warnings without blocking a save.
Multi-day windows, multiple matches and changes that would reverse the other
stay's dates leave that stay untouched.

Long-press **Add a stay** to start a draft on **Today** or **End of last stay**.
The next tap repeats that choice on this device. The latter uses the latest possible
last day across all stays, including past stays, and falls back to today for an empty itinerary.
Long-press any saved stay and choose **Add next stay** to start on that specific stay's
latest possible last day. This leaves the default for **Add a stay** unchanged.

The destination picker lists tracked regions first. **Visited or planned** includes
other supported regions from recorded visits across all years, stays with future
days, and the Home region used to estimate time between stays.

The scene shares one planning snapshot. Closing the planner does not discard a
started read or leave forecasts loading. A newer read still supersedes an older result.

The planner offers **Past travel pattern** or one **Home region** for future gaps.
Home does not change the tracked-region selection. Untracked destinations link to
region settings. Historical estimates start April 1. Home estimates are available
throughout the current year. Plans can extend into future years. The visible-year
selector includes those years for Calendar and Timeline navigation.

The estimate panel shows recorded, planned, and assumed or projected day counts.
Flexible plans produce independent per-region ranges. A range describes possible
date choices, not a statistical confidence interval. Locations, Calendar, and Timeline
show estimate rows for regions saved in Settings > Regions. A saved region can appear
before its first recorded visit if a planned stay or the Home setting gives it
estimated days. Stays in other regions still count as time away when calculating
these estimates. Recorded location-card rankings remain independent of plans.

Calendar and Timeline mark explicit plans, possible dates, and Home assumptions.
Each timeline stay opens its own editor. Future intent never becomes recorded history
as dates pass. Appearance settings can hide estimates without removing plans or Home.
The Estimated Time settings page also opens the planner.

On Locations, the collapsible estimate uses soft glass with faint security print, primary-region watermarks, and a translucent black outer stroke.
Flat appearance and Reduce Transparency use opaque paper. Calendar, Timeline, and discovery panels retain their passport-visa appearance.
The estimate's outline sits outside the card in both Standard and Flat, blending with the surrounding background.
`LocationForecastSummary` owns the Locations disclosure and expansion state. It shares
`LocationForecastContent` (forecast rows and planning controls) with the always-expanded
`LocationForecastPanel` used by Your Year and discovery. Neither shared content nor the detailed
panel uses expansion state to choose its surface.
A neutral microprint border repeats the two main location-card silhouettes. Solid and hatched treatments distinguish
recorded totals from projected totals. The range band shows uncertainty at its outer edge.

When Locations has exactly two visible primary cards, a live reversal between them holds the previous counts and order through the existing reveal
delay. The winning card then passes above the other card and settles with the
count morph and one haptic in the same beat. Initial loads, year changes, hidden
updates, and changes involving more than two cards update without the spatial
flourish. Reduce Motion replaces the pass with a brief fade emphasis.

DEBUG builds include Card Designer Studio under Settings → Appearance. It
edits a versioned, persisted draft of the regular, compact, and shared card
presentation, previews both appearances with live tilt, and exports the full
result—or only its changes from the app defaults—as shareable or clipboard JSON
and Swift. The draft affects the rest of the app only while “Apply to App” is
enabled. That switch intentionally resets on every launch.

The separate DEBUG Ranking Animation Lab appears directly below Card Designer
Studio. It replays the production ranked-card coordinator and provides
session-only controls for the pass motion. It does not modify Card Designer
drafts, exports, or the app-wide card override.

## Previews

Every previewable component ships a `#Preview` (wrapped in `#if DEBUG`) built
from **`PreviewSupport`** — synchronous, in-memory fixtures that never touch
disk, CloudKit, or CoreLocation. Pull services and models from there rather than
constructing them inline, and cover the empty / loaded / edge states, not just
the happy path. See the feature's
[UI construction contracts](../Guidance/presentation.md#ui-construction).

## Flyover

`Sources/Developer/Flyover` owns an explicit `WhereFlyoverScreenID` catalog.
Screen identities derive from their view types. Each view declares its own
registration and forward routes. Catalog tests check that each registration
appears once. The planning routes connect Locations, Planned stays, and the
individual stay editor.
The catalog does not use source scanning or macros to discover navigation.

Opening Flyover asynchronously builds one `WhereScope.demo` and shares its
seeded in-memory services, preferences, and session across live frames. That
scope is never activated and never log-routed. The app's current scope remains
untouched. The loader constructs and retains the completed catalog once, so
host-view updates preserve those frame fixtures and their controls. Synthetic
`PreviewSupport` states fill the gaps the demo data cannot express cleanly
(empty, failed, unavailable, widget, and intent-snippet states). Frame-local
controls can mutate only their own observable fixture—for example, Locations
can show or hide its Resolve toolbar item—and Reset restores that fixture.

Overview frames ignore hit testing so embedded navigation containers cannot
fight the canvas. Leaf screens receive an isolated navigation stack so their
titles, toolbar items, and destinations render inside the frame rather than
escaping into the Developer Tools stack. App roots, widgets, and snippets opt
out. Selecting the inspect button opens the same screen in a full-screen
interactive viewport. Flyover's appearance, device, Dynamic Type, contrast,
layout-direction, and bold-text choices are session-only and apply only to
registered content.

`WhereFlyoverWebExportTests` is the hosted static-export adapter. It reads the
request supplied by `./flyover export` and otherwise returns without work. One
`WhereFlyoverWorld` supplies every capture in an export. Its frozen date,
in-memory store, in-memory preferences, no-op services, private logs, and
Broadway root are the same synthetic fixtures used by native Flyover. The
export never activates that scope or reads app data.

`WhereFlyoverScreenID.exportIdentifier` maps normal screens to their reflected
type name. Contextual screens include both reflected type names. Snapshot-backed
variant IDs use the snapshot case name. Flyover supplies its own viewport for cases
with no snapshot configurations and skips cases used only for accessibility annotations.
These identifiers are stable web and
deep-link identities; process-local `ObjectIdentifier` values never leave the
runtime catalog.

### Artwork loading

`regionArtworkTask` reads the root-injected outline cache and ties loading to the
view's request identity. `RegionArtworkModel` publishes only complete results
from the latest uncancelled operation and hides artwork for mismatched display
keys. Region cards use a separate static-artwork key to retain their outlines
while recorded points refresh. Each surface owns its resolutions and rendering.

Portugal and Spain use a closer view for decorative artwork. The cache selects
whole land components east of 11° W and fits their actual bounds. This keeps the
Balearics, Ceuta and Melilla in the Spanish silhouette. When visible fixes include
the Azores, Madeira or Canaries, the card loads the complete country watermark
and projects all dots in that same frame. They update together. Stamps and borders
keep the closer view. Hiding dots restores it on the watermark too. The usual
land mask and point density limits still apply. Maps and tracking always use
their complete source geometries.

### Locations composition

`LocationsView` owns navigation, sheets, the calendar transition namespace, and
card presentation state. The selected card, title, and calendar share one navigation
selection. Each opening owns its zoom state. SwiftUI animates the previous calendar
away while navigation identifies the current one. Locations shows the browse pane
until it has a report. A newly selected calendar enters once it has a nonempty
viewport and the selected year's data. A late measurement can only reveal the
opening that requested it. Ranked content and short states render through
separate named views, with shared flight-notice and estimate-panel components.
These boundaries limit the SwiftUI value copies made during launch; the matching
view-size tests guard each body against growth.

### Region backgrounds

Locations and Your Year use a stationary monochrome pattern of all regions
visited in the selected year, including manually recorded visits and Elsewhere.
Planned stays, its editor, and Resolve use the same pattern. Apply
`.visitedRegionsSheetBackground(report)` to the root content inside a sheet's
navigation stack to print the pattern on the system's grouped background behind
a native list or form.
The Elsewhere cards share the Locations background. Their standalone preview
uses the same renderer with its resolved non-primary regions.
The catch-all Other entry is omitted because it has no geographic outline.
Catalog order keeps the pattern stable when card rankings change. Planned stays
do not contribute. The shared outline cache supplies the region paths. Full-view
rosette rings sit behind staggered region outlines with a half-cell row offset. Slender
regions receive a bounded size adjustment to balance their visual weight. The
monochrome ink uses faint strokes without a shadow or blur. Appearance belongs
to `WhereStylesheet.locationsBackground`; Reduce Transparency hides the ink.
Without resolved regions, the background shows only the full-view rosette texture.
The standalone preview keeps its outlines with retained content during same-year refresh failures.

## Testing

Swift Testing in [`Tests/`](Tests) (`WhereUITests`), hosted in `StuffTestHost`
and linking `TestHostSupport` (`show(_:perform:)`, `waitFor`). View models are
driven against a `ScriptedLocationSource` + in-memory `SwiftDataStore` (never
the on-disk/CloudKit store). Internal types are reached via
`@testable import WhereUI`.

Distinct visual behavior has selected image coverage in [`SnapshotTests/`](SnapshotTests).
Reference images live under `SnapshotTests/__Snapshots__/` in Git LFS.
Each covered view declares its matrix through a colocated `SnapshotProviding` conformance,
shared with its `#Preview` cutsheet (`Self.snapshotPreviews`).
`whereSnapshot` and `whereThemeSnapshot` forward SnapshotKit's readiness hooks.
They inject `PreviewSupport.snapshotArtworkCache`, one actor per process for
paths keyed by region, frame and resolution. Explicit artwork preparation uses the
same cache. Broadway roots reuse an inherited cache and own a fallback when
none is supplied, so nested roots preserve the injected dependency. The shared
cache stores geometry projections and paths, never recorded locations. Unit tests for initial loading inject fresh
caches. Geometry remains lazy; independent production roots continue to create their own caches.
Fixed sample report and location values also initialize once per process. The
report-details wrapper still creates its calendar on each call; models, services,
and preferences retain their existing fixture ownership except for the two image matrices below.
The 33 adaptive MainTabs cases outside the narrow viewport and eight Device Layout Lab cases inject
`SnapshotWorldFixture.shared.load` from their image suites. They initialize one
standard demo world per test process, including its session, report, services, and
preferences. Each case retains its own loading model, view state, navigation, and
readiness hooks. These captures perform no user edits. A canceled caller cannot
publish loaded state or cancel another capture's initialization; a failed build
can retry. Ordinary snapshot providers and previews still build fresh worlds,
as do the separate cold/preloaded image regression and lifecycle/mutation tests.
The three narrow-window cases also keep fresh worlds: warm initialization changes
native tab-bar geometry in the detached compact iPad viewport on Xcode/iOS 27.2.
Preparing before mounting and increasing settling to 1.5s did not restore the
existing geometry. The final captures retain their original 0.5s settle floor.
Use `prepareForCapture` for fixture or artwork readiness before the first capture
settle. Height-changing loads use `onReadyToMeasure`; actions that need settled
UI retain `onReadyToSnapshot`.
The 17 welcome/update MainTabs captures await the existing mounted activation task
before settling. Their DEBUG-only hook consumes one completion receipt per mount;
rehosting retains the receipt, while capture retries create a new one. Cancellation
ends the wait and prevents the mounted task from publishing completion. This hook
assumes the fixtures' fixed scene phase and unchanged data; it is not a general
scene-idle signal. Other MainTabs families keep their existing readiness and floors.
Device, appearance, Dynamic Type, contrast, and annotation configurations cover specific rendering risks.
Additional states can use one baseline or focused traits. Preview and Flyover states do not each require a recorded image.
Explore Features shares a representative gallery matrix with
large-type checks on dense content. The updater wrapper records only host integration;
its shared fixture builder still supplies all scenarios to previews and Flyover.
Each covered view has a matching `FooSnapshotTests`
suite, so its references live in their own `__Snapshots__/`
directory. They build as this module's own `WhereUISnapshotTests` bundle, which
runs alongside the other modules' image suites in the shared
`StuffSnapshotTests` scheme and its CI job.

The full Where Flyover overview is excluded because unrelated screen changes
invalidate its reference. Individual screen suites and the shared Flyover suite
provide image coverage.

To re-record after an intentional UI change (see the
[SnapshotKitTesting README](../../Shared/SnapshotKitTesting/README.md#recording)
for the mode values):

```bash
./test --snapshots --only WhereUISnapshotTests/RegionSummaryCardSnapshotTests --record failed
```

Then review and commit the images.

### Theme snapshot coverage

`whereThemeSnapshot` renders a production component in every `WhereTheme`, with
Standard first, as one labeled comparison sheet per trait configuration. Add
component states beside their owning view. Use the broad component matrix for a
representative state and focused light/dark cases for additional states.

Use `whereSnapshot` for screen integration. Locations retains per-theme coverage;
appearance pickers retain selection-state coverage. Avoid repeating entire screens
for changes confined to a child component. Standard references keep existing paths,
Flat screen references use `flat/`, and comparison sheets use `themes/`. Special
traits nest under the group's `other/` directory. Review sheet PNGs before recording. Their embedded panel maps are part of the
reference; preserve PNG metadata when copying them.

Calendar month sections, day rows, and Timeline rows measure eagerly. This gives
full-content snapshots their complete height before capture. Timeline measurement
also avoids blank trailing space from lazy estimates in its bottom-anchored scroll view.
Most calendar content images show one representative month built by `CalendarModel`.
They use the production `MonthGridView` report initializer, including planning visibility,
focus, and summaries, and shrink to their complete height at the normal content width.
The month data is synchronous, so measurement is immediate while final pixel settling
remains enabled. FullYear and HistoryColumn retain full month-list coverage. YearView
keeps phone light/dark screen integration and a focused mode-picker trait matrix.
The distinct year-overview layouts retain their existing coverage, including AX5.
Ordinary calendar scenario previews and Flyover keep full screens; the separate
Snapshot subjects preview mirrors the focused image matrix.

Full-calendar and overview cases with explicit readiness await the mounted month
task's presentation reconciliation before measuring. Each configuration has its own
readiness holder; each mounted host creates fresh content, including retries and
theme panels. Measurement-to-capture rehosting retains that content. The hook consumes
one mount registration and observes its year, with cancellation at both waits.

Developer Overlay snapshots retain their scene for native glass rendering. Detached
windows produce material bands and clipping in the menu. The retained-scene
cases keep their device traits, content clearance, and full-content sizing.
