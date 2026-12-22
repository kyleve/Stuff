#if DEBUG
    @_spi(Testing) import InstallerKitUI
#endif
import BroadwayUI
import InstallerKit
import RegionKit
import SFSafeSymbols
import SnapshotKit
import SwiftUI
@_spi(Testing) import WhereCore

/// The logged-in tab bar — the launch *destination* once the runner reaches
/// `.ready`, not a launch step. Owns the scene-scoped ``YearReportModel`` as
/// `@State` and drives its store-change subscription from `scenePhase` (active →
/// subscribe + pull, background → cancel — closing the headless-relaunch rescan
/// leak).
///
/// Locations owns the Elsewhere panel so new visits never move the tabs.
/// Each tab receives the report directly and the always-on `WhereSession`
/// coordinator through the environment.
struct MainTabs: View {
    enum TabID: Hashable, CaseIterable {
        case locations
        case year
        case settings
    }

    @State private var report: YearReportModel
    @State private var recordingWarning: RecordingConfigurationWarningModel
    @State private var welcome: LocationWelcomeModel
    @State private var planningDestination: PlannedStaysDestination?
    @State private var selection: TabID = .locations
    private var previewConfiguration = PreviewConfiguration()

    #if DEBUG
        private var snapshotReadiness: MainTabsSnapshotReadiness?
        /// Create after mounting: retries reuse this view value but need a fresh receipt.
        /// Rehosting the same controller retains its receipt without another registration.
        @State private var snapshotMount: MainTabsSnapshotReadiness.Mount?
    #endif

    /// Initial tab content for lab and snapshot fixtures; each tab owns its live state.
    private struct PreviewConfiguration {
        var region: Region?
        var initiallyShowingElsewhere = false
        var settingsRoute: SettingsRoute?
        var yearMode: YearMode = .calendar
    }

    @Environment(UpdateModel.self) private var updates: UpdateModel?
    @Environment(\.isInDemoMode) private var isInDemoMode
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.stylesheet) private var stylesheet
    private let recordingWarningSource: RecordingConfigurationWarningModel.Source
    private let allowsWelcomeLookup: Bool

    /// Build the scene's report model from the coordinator's service layer.
    /// `initialDetails` / `selectedYear` are the preview/test seam threaded from
    /// `WhereModel`; both are nil / the current year in the app.
    init(session: WhereSession, initialDetails: YearReportDetails?, selectedYear: Int) {
        let recordingWarningSource = RecordingConfigurationWarningModel.Source(session: session)
        self.recordingWarningSource = recordingWarningSource
        allowsWelcomeLookup = true
        _report = State(initialValue: YearReportModel(
            services: session.services,
            details: initialDetails,
            selectedYear: selectedYear,
            preferences: session.preferences,
            now: session.now,
        ))
        _recordingWarning = State(initialValue: RecordingConfigurationWarningModel(
            preferences: recordingWarningSource.preferences,
        ))
        _welcome = State(initialValue: LocationWelcomeModel(
            services: session.services,
            preferences: session.preferences,
            now: session.now,
        ))
    }

    private func isCalendarActive(in tab: TabID) -> Bool {
        selection == tab && welcomePresentation == nil
    }

    var body: some View {
        TabView(selection: $selection) {
            Tab(
                String(localized: .tabLocations),
                systemSymbol: .locationFill,
                value: TabID.locations,
            ) {
                LocationsView(
                    report: report,
                    initialRegion: previewConfiguration.region,
                    initiallyShowingElsewhere: previewConfiguration.initiallyShowingElsewhere,
                )
                .environment(\.calendarActive, isCalendarActive(in: .locations))
                .reportingDeveloperTabBarInset()
            }

            Tab(String(localized: .tabYear), systemSymbol: .calendar, value: TabID.year) {
                YearView(report: report, initialMode: previewConfiguration.yearMode)
                    .environment(\.calendarActive, isCalendarActive(in: .year))
                    .reportingDeveloperTabBarInset()
            }

            Tab(value: TabID.settings) {
                SettingsView(
                    report: report,
                    recordingWarning: recordingWarning,
                    initialRoute: previewConfiguration.settingsRoute,
                )
                .reportingDeveloperTabBarInset()
            } label: {
                RecordingConfigurationWarningTabLabel(
                    model: recordingWarning,
                    source: recordingWarningSource,
                    updateTitle: isInDemoMode ? nil : updates?.attentionTitle,
                )
            }
            .badge((recordingWarning.isPresented ? 1 : 0) +
                ((!isInDemoMode && updates?.needsAttention == true) ? 1 : 0))
        }
        .bScrollRestorationScope()
        .whereTooltipContainer()
        .accessibilityHidden(welcomePresentation != nil)
        .tabViewBottomAccessory(isEnabled: welcomeAccessory != nil) {
            if let welcomeAccessory {
                LocationWelcomeStatusAccessory(accessory: welcomeAccessory)
            }
        }
        // Keep the tab bar fixed — don't minimize it as content scrolls.
        .tabBarMinimizeBehavior(.never)
        .overlay {
            LocationWelcomeOverlay(
                presentation: welcomePresentation,
                dismissAction: welcome.dismiss,
                planStayAction: welcomePlanStayAction,
            )
        }
        // Subscribe + pull once the scene is on screen, and again whenever it
        // returns to the foreground; cancel the subscription on background so a
        // backgrounded scene drives no refreshes.
        .task {
            #if DEBUG
                if snapshotMount == nil, !Task.isCancelled {
                    snapshotMount = snapshotReadiness?.registerMount()
                }
            #endif
            await report.activate()
            #if DEBUG
                if !Task.isCancelled {
                    snapshotMount?.didActivate = true
                }
            #endif
        }
        .task(id: isUpdateCheckActive) {
            guard isUpdateCheckActive else { return }
            await updates?.refresh(force: false)
        }
        .task(id: scenePhase == .active) {
            guard allowsWelcomeLookup else { return }
            guard scenePhase == .active else {
                welcome.deactivate()
                return
            }
            await welcome.activate(scopeChanged: report.updateRegionWelcomeScope)
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
                case .active:
                    Task { await report.activate() }
                case .background:
                    report.deactivate()
                case .inactive:
                    break
                @unknown default:
                    break
            }
        }
        .sheet(item: $planningDestination) { destination in
            PlannedStaysDestinationView(destination: destination, report: report)
        }
    }

    private var isUpdateCheckActive: Bool {
        scenePhase == .active && !isInDemoMode
    }

    private var welcomePresentation: LocationWelcomeModel.Presentation? {
        guard report.regionWelcomeScope != .none else { return nil }
        return welcome.presentation
    }

    private var welcomeAccessory: LocationWelcomeModel.Accessory? {
        guard report.regionWelcomeScope != .none, welcomePresentation == nil else { return nil }
        return welcome.accessory
    }

    private var welcomePlanStayAction: ((Region) -> Void)? {
        guard report.showsEstimatedTimeAndPlanning else { return nil }
        return planStayFromWelcome
    }

    private func planStayFromWelcome(_ region: Region) {
        withAnimation(stylesheet.locationWelcome.motion.departure.animation) {
            welcome.dismiss()
        } completion: {
            planningDestination = .new(region)
        }
    }

    #if DEBUG
        init(
            session: WhereSession,
            report: YearReportModel,
            welcome: LocationWelcomeModel,
            selection: TabID,
            initiallyShowingElsewhere: Bool = false,
            snapshotReadiness: MainTabsSnapshotReadiness? = nil,
        ) {
            let recordingWarningSource = RecordingConfigurationWarningModel.Source(session: session)
            self.recordingWarningSource = recordingWarningSource
            allowsWelcomeLookup = false
            _report = State(initialValue: report)
            _recordingWarning = State(initialValue: RecordingConfigurationWarningModel(
                preferences: recordingWarningSource.preferences,
            ))
            _welcome = State(initialValue: welcome)
            _selection = State(initialValue: selection)
            previewConfiguration.initiallyShowingElsewhere = initiallyShowingElsewhere
            self.snapshotReadiness = snapshotReadiness
        }

        /// Retains the production shell around a separately built in-memory lab world.
        init(
            world: WhereFlyoverWorld,
            tab: TabID = .locations,
            region: Region? = nil,
            settingsRoute: SettingsRoute? = nil,
            yearMode: YearMode = .calendar,
        ) {
            self.init(
                session: world.session,
                report: world.report,
                welcome: LocationWelcomeModel(
                    services: world.scope.services,
                    preferences: world.scope.preferences,
                    now: world.session.now,
                ),
                selection: tab,
            )
            previewConfiguration = PreviewConfiguration(
                region: region,
                settingsRoute: settingsRoute,
                yearMode: yearMode,
            )
        }
    #endif
}

#if DEBUG
    extension MainTabs: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            snapshots(buildWorld: WhereFlyoverWorld.build)
        }

        static func snapshots(
            buildWorld: @escaping @MainActor () async throws -> WhereFlyoverWorld,
        ) -> [SnapshotCase] {
            let fastConfigurations: [SnapshotConfiguration] = .phoneLightDark + [
                SnapshotConfiguration(device: .iPhone, snapshotType: .accessibility),
            ]
            let largeTypeConfigurations = [
                SnapshotConfiguration(dynamicType: .accessibility5, device: .iPhone),
            ]
            let panelConfigurations: [SnapshotConfiguration] =
                .fullContentPhoneLightDarkWithAX5AndAnnotations + [
                    SnapshotConfiguration(device: .iPadFullContent),
                ]
            return fastConfigurations.flatMap { configuration in
                snapshotCases(
                    configurations: [configuration],
                    settle: .settled,
                    includeWelcomeYear: configuration.colorScheme == .light && configuration
                        .snapshotType == .standard,
                )
            } + largeTypeConfigurations.flatMap { configuration in
                snapshotCases(
                    configurations: [configuration],
                    settle: .settledAtLeast(minDuration: 1.0),
                    includeWelcomeYear: false,
                )
            } + [
                elsewhereSnapshot(.collapsed),
                elsewhereSnapshot(.single),
                elsewhereSnapshot(.withAccessory),
                elsewhereSnapshot(theme: .alternate),
            ]
                + panelConfigurations.map { elsewhereSnapshot(configuration: $0) }
                + adaptiveSnapshots(includingEquivalentPoses: false, buildWorld: buildWorld)
        }

        /// One case per preview identity; capture-only trait repetitions stay in `snapshots`.
        enum PreviewScenarios: SnapshotProviding {
            static var snapshots: [SnapshotCase] {
                MainTabs.snapshotCases(
                    configurations: [SnapshotConfiguration(device: .iPhone)],
                    settle: .settled,
                    includeWelcomeYear: true,
                )
                MainTabs.elsewhereSnapshot(.collapsed, isPreview: true)
                MainTabs.elsewhereSnapshot(.single, isPreview: true)
                MainTabs.elsewhereSnapshot(isPreview: true)
                MainTabs.elsewhereSnapshot(theme: .alternate, isPreview: true)
                MainTabs.adaptiveSnapshots(includingEquivalentPoses: true, includingTraits: false)
            }
        }

        private enum ElsewhereScenario: String {
            case collapsed = "ElsewhereCollapsed"
            case expanded = "Elsewhere"
            case single = "ElsewhereSingle"
            case withAccessory = "ElsewhereWithAccessory"
        }

        private static func elsewhereSnapshot(
            _ scenario: ElsewhereScenario = .expanded,
            configuration: SnapshotConfiguration = .init(device: .iPhoneFullContent),
            theme: WhereTheme = .standard,
            isPreview: Bool = false,
        ) -> SnapshotCase {
            let fixture = ElsewhereFixture(scenario: scenario)
            return whereSnapshot(
                name: theme == .standard ? scenario.rawValue : "FlatElsewhere",
                configurations: [configuration],
                theme: theme,
                onReadyToMeasure: { await fixture.prepare() },
                prepareForCapture: { await fixture.prepareArtwork() },
            ) {
                PreparedElsewhereSnapshot(fixture: fixture)
                    .task {
                        // SnapshotCase previews do not invoke capture readiness hooks.
                        if isPreview {
                            await fixture.prepare()
                            await fixture.prepareArtwork()
                        }
                    }
            }
        }

        /// Each capture gets its own store. Listing the preview cases should open none of them.
        @MainActor
        private final class ElsewhereFixture {
            let scenario: ElsewhereScenario
            lazy var session = PreviewSupport.loadedSession()
            lazy var report = YearReportModel(
                services: session.services,
                selectedYear: PreviewSupport.year,
                preferences: session.preferences,
                now: session.now,
            )
            lazy var welcome = LocationWelcomeModel(
                services: session.services,
                preferences: session.preferences,
                now: session.now,
            )

            var expanded: Bool {
                switch scenario {
                    case .collapsed: false
                    case .expanded, .single, .withAccessory: true
                }
            }

            init(scenario: ElsewhereScenario) {
                self.scenario = scenario
            }

            func prepare() async {
                switch scenario {
                    case .withAccessory: welcome.showPreciseLocationActionForTesting()
                    case .collapsed, .expanded,
                         .single: session.preferences.regionWelcomeScope = .none
                }
                try! await session.services.setPrimaryRegions([
                    PrimaryRegion(region: .california, appearance: nil, order: 0),
                    PrimaryRegion(region: .newYork, appearance: nil, order: 1),
                ])
                let nevada = Region(rawValue: "us-NV")!
                let oregon = Region(rawValue: "us-OR")!
                // The last day contributes to two cards but counts once in the row.
                var visits: [Set<Region>] = [[.newYork], [.california], [nevada]]
                switch scenario {
                    case .single: break
                    case .collapsed, .expanded, .withAccessory:
                        visits.append([.ontario])
                        visits.append([nevada, oregon])
                }
                for (index, regions) in visits.enumerated() {
                    let day = CalendarDay(year: PreviewSupport.year, month: 6, day: index + 1)
                    try! await session.services.journal.addManualDay(
                        date: day.startOfDay(in: report.calendar),
                        regions: regions,
                        audit: nil,
                    )
                }
                await report.refreshAll(forceDataIssueCount: true)
                if expanded, let input = report.elsewhereInput {
                    await report.elsewhere.refresh(input)
                }
            }

            func prepareArtwork() async {
                await PreviewSupport.loadCardArtwork(
                    for: LocationsBackgroundArtwork.regions(in: report.ranking),
                    cache: PreviewSupport.snapshotArtworkCache,
                )
            }
        }

        private struct PreparedElsewhereSnapshot: View {
            let fixture: ElsewhereFixture

            var body: some View {
                if fixture.report.loadState == .loaded {
                    MainTabs(
                        session: fixture.session,
                        report: fixture.report,
                        welcome: fixture.welcome,
                        selection: .locations,
                        initiallyShowingElsewhere: fixture.expanded,
                    )
                    .environment(fixture.session)
                    .environment(\.scenePhase, .inactive)
                } else {
                    ProgressView()
                }
            }
        }

        /// Viewport composition supplements the full-content Locations, calendar, timeline,
        /// and Settings matrices. Synthetic regions exercise the production layout policy.
        private static func adaptiveSnapshots(
            includingEquivalentPoses: Bool,
            includingTraits: Bool = true,
            buildWorld: @escaping @MainActor () async throws
                -> WhereFlyoverWorld = WhereFlyoverWorld.build,
        ) -> [SnapshotCase] {
            let tabs = TabID.allCases
            var cases = tabs.flatMap { tab in
                SnapshotConfiguration.DuoPose.allCases.filter { pose in
                    // These surfaces render identically at the same viewport size.
                    // Locations still uses the reserved regions, so keep every pose.
                    if includingEquivalentPoses {
                        return true
                    }
                    return switch tab {
                        case .year: pose != .tabletop
                        case .settings: pose != .tabletop && pose != .book
                        case .locations: true
                    }
                }.map { pose in
                    adaptiveSnapshot(
                        tab: tab,
                        pose: pose,
                        configuration: SnapshotConfiguration(device: pose.frame),
                        selection: .none,
                        buildWorld: buildWorld,
                    )
                }
            }
            for tab in tabs where includingTraits {
                let pose = SnapshotConfiguration.DuoPose.innerPortrait
                let configurations = [
                    SnapshotConfiguration(colorScheme: .dark, device: pose.frame),
                    SnapshotConfiguration(dynamicType: .accessibility5, device: pose.frame),
                    SnapshotConfiguration(contrast: .increased, device: pose.frame),
                    SnapshotConfiguration(device: pose.frame, snapshotType: .accessibility),
                ]
                cases += configurations.map { configuration in
                    adaptiveSnapshot(
                        tab: tab,
                        pose: pose,
                        configuration: configuration,
                        selection: .none,
                        buildWorld: buildWorld,
                    )
                }
            }
            cases.append(adaptiveSnapshot(
                tab: .locations,
                pose: .outerPortrait,
                configuration: SnapshotConfiguration(device: .duoOuterPortrait),
                selection: .region,
                buildWorld: buildWorld,
            ))
            for pose in [SnapshotConfiguration.DuoPose.innerPortrait, .tabletop, .book] {
                cases.append(adaptiveSnapshot(
                    tab: .locations,
                    pose: pose,
                    configuration: SnapshotConfiguration(device: pose.frame),
                    selection: .region,
                    buildWorld: buildWorld,
                ))
                if includingEquivalentPoses || pose != .tabletop {
                    cases.append(adaptiveSnapshot(
                        tab: .year,
                        pose: pose,
                        configuration: SnapshotConfiguration(device: pose.frame),
                        selection: .timeline,
                        buildWorld: buildWorld,
                    ))
                }
            }
            cases.append(adaptiveSnapshot(
                tab: .settings,
                pose: .innerPortrait,
                configuration: SnapshotConfiguration(device: .duoInnerPortrait),
                selection: .settings,
                buildWorld: buildWorld,
            ))
            return cases
        }

        private static func adaptiveSnapshot(
            tab: TabID,
            pose: SnapshotConfiguration.DuoPose,
            configuration: SnapshotConfiguration,
            selection: DuoLayoutSnapshotFixture.Selection,
            buildWorld: @escaping @MainActor () async throws -> WhereFlyoverWorld,
        ) -> SnapshotCase {
            let tabName = switch tab {
                case .locations: "Locations"
                case .year: "Year"
                case .settings: "Settings"
            }
            let fixture = DuoLayoutSnapshotFixture(
                tab: tab,
                selection: selection,
                // The detached compact-pad viewport lays out native tab chrome differently
                // with a warm world, even after 1.5s settling (Xcode/iOS 27.2, 2026-11-17).
                // Keep these three cold starts until the renderer's warm geometry is fixed.
                buildWorld: pose == .narrow ? WhereFlyoverWorld.build : buildWorld,
            )
            let selectionName = switch selection {
                case .none: ""
                case .region, .settings: "-Selected"
                case .timeline: "-Timeline"
            }
            return whereSnapshot(
                name: "Adaptive-" + tabName + "-" + pose.rawValue + selectionName,
                configurations: [configuration],
                // Remeasured after awaited preparation on Xcode 27.2 / iOS 27.2
                // (2026-11-17): 0.25s adds pixel drift. Keep a native-glass floor
                // and both accessibility passes with the measured 0.5s policy.
                // The derived readiness/settle ceiling is 3s before CI scaling.
                settle: .settledAtLeast(minDuration: 0.5),
                prepareForCapture: {
                    await fixture.prepare()
                },
            ) {
                DuoLayoutSnapshotScene(fixture: fixture, pose: pose)
            }
        }

        @SnapshotCaseBuilder private static func snapshotCases(
            configurations: [SnapshotConfiguration],
            settle: SnapshotSettle,
            includeWelcomeYear: Bool,
        ) -> [SnapshotCase] {
            snapshot(
                name: "UpdateAvailable",
                configurations: configurations,
                settle: settle,
                selection: .year,
                updates: InstallerPreview.model(.available),
                configure: { _ in },
            )
            snapshot(
                name: "WelcomeLocations",
                configurations: configurations,
                settle: settle,
                selection: .locations,
            ) { welcome in
                welcome.presentForTesting(region: .newYork)
            }
            if includeWelcomeYear {
                snapshot(
                    name: "WelcomeYear",
                    configurations: configurations,
                    settle: settle,
                    selection: .year,
                ) { welcome in
                    welcome.presentForTesting(region: .newYork)
                }
            }
            snapshot(
                name: "WelcomeLocating",
                configurations: configurations,
                settle: settle,
                selection: .year,
            ) { welcome in
                welcome.showLocatingForTesting()
            }
            snapshot(
                name: "WelcomeActionRequired",
                configurations: configurations,
                settle: settle,
                selection: .year,
            ) { welcome in
                welcome.showPreciseLocationActionForTesting()
            }
        }

        private static func snapshot(
            name: String,
            configurations: [SnapshotConfiguration],
            settle: SnapshotSettle,
            selection: TabID,
            theme: WhereTheme = .standard,
            updates: UpdateModel? = nil,
            configure: (LocationWelcomeModel) -> Void,
        ) -> SnapshotCase {
            // Shell snapshots use January to avoid unrelated long-calendar scrolling.
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
            let snapshotNow = calendar.date(from: DateComponents(
                year: PreviewSupport.year,
                month: 1,
                day: 15,
                hour: 12,
            ))!
            let session = PreviewSupport.loadedSession(now: { snapshotNow })
            // Match the fixture store before mounting the tab container so a
            // loading transition cannot race the calendar's initial positioning.
            let report = YearReportModel(
                services: session.services,
                details: YearReportDetails(
                    primaryRegions: [.california, .newYork],
                    report: YearReport(year: PreviewSupport.year, days: [], totals: [:]),
                    primaryRegionLocations: [:],
                ),
                selectedYear: PreviewSupport.year,
                preferences: session.preferences,
                now: session.now,
            )
            let welcome = LocationWelcomeModel(
                services: session.services,
                preferences: session.preferences,
                now: session.now,
            )
            configure(welcome)
            let readiness = MainTabsSnapshotReadiness()
            return whereSnapshot(
                name: name,
                configurations: configurations,
                theme: theme,
                measurementReadiness: .immediate,
                settle: settle,
                prepareForCapture: { await readiness.waitForActivation() },
            ) {
                MainTabs(
                    session: session,
                    report: report,
                    welcome: welcome,
                    selection: selection,
                    snapshotReadiness: readiness,
                )
                .environment(session)
                .environment(updates)
                .environment(\.scenePhase, updates == nil ? .inactive : .active)
            }
        }
    }

    private struct MainTabsPreview: View {
        private let session = PreviewSupport.loadedSession()

        var body: some View {
            MainTabs(
                session: session,
                initialDetails: PreviewSupport.sampleYearReportDetails(),
                selectedYear: PreviewSupport.year,
            )
            .environment(session)
            .whereBroadwayRoot()
        }
    }

    #Preview {
        MainTabsPreview()
    }

    #Preview("Scenarios") {
        MainTabs.PreviewScenarios.snapshotPreviews
    }
#endif

/// Settings tab label that owns the warning badge's refresh lifecycle and accessible meaning.
private struct RecordingConfigurationWarningTabLabel: View {
    let model: RecordingConfigurationWarningModel
    let source: RecordingConfigurationWarningModel.Source
    var updateTitle: String?

    var body: some View {
        let inputs = source.localInputs
        Label(String(localized: .tabSettings), systemSymbol: .gearshapeFill)
            .accessibilityValue(
                [
                    model.isPresented ? String(localized: .settingsRecordingWarningTitle) : nil,
                    updateTitle,
                ]
                .compactMap(\.self).joined(separator: ", "),
            )
            .task(id: inputs) {
                await model.refresh(inputs, from: source)
            }
            .task {
                await model.observeAuthorityChanges(from: source)
            }
    }
}

#if DEBUG
    #Preview("Recording warning tab label") {
        let session = PreviewSupport.loadedSession()
        let model = PreviewSupport.recordingConfigurationWarningModel()
        TabView(selection: .constant(0)) {
            Tab(value: 0) {
                Color.clear
            } label: {
                RecordingConfigurationWarningTabLabel(
                    model: model,
                    source: RecordingConfigurationWarningModel.Source(session: session),
                )
            }
            .badge(model.isPresented ? 1 : 0)
        }
    }
#endif

/// Compact acquisition or recovery status hosted above the app's tab bar.
struct LocationWelcomeStatusAccessory: View {
    let accessory: LocationWelcomeModel.Accessory

    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        switch accessory {
            case .locating:
                LocationFindingStatus(style: style)

            case let .actionRequired(action):
                LocationSettingsButton(style: style, action: action)
        }
    }

    private var style: WhereStylesheet.LocationWelcomeStyle.Accessory {
        stylesheet.locationWelcome.accessory
    }
}

private struct LocationFindingStatus: View {
    let style: WhereStylesheet.LocationWelcomeStyle.Accessory
    @MotionIsStatic private var motionIsStatic

    var body: some View {
        HStack(spacing: style.contentSpacing) {
            if motionIsStatic {
                Image(systemSymbol: .locationFill)
                    .font(.system(size: style.symbolSize, weight: .semibold))
                    .accessibilityHidden(true)
            } else {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityHidden(true)
            }
            Text(String(localized: .locationWelcomeFinding))
                .font(style.titleFont)
        }
        .padding(.horizontal, style.horizontalPadding)
        .padding(.vertical, style.verticalPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#if DEBUG
    #Preview("Finding") {
        LocationWelcomeStatusAccessory(accessory: .locating)
            .whereBroadwayRoot()
    }

    #Preview("Action required") {
        LocationWelcomeStatusAccessory(accessory: .actionRequired(.preciseLocation))
            .whereBroadwayRoot()
    }
#endif
