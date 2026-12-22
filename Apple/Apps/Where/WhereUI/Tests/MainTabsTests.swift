import AccessibilitySnapshotParser
import BroadwayUI
import InstallerKit
@_spi(Testing) import InstallerKitUI
import RegionKit
import SnapshotKit
import SwiftUI
import TestHostSupport
import Testing
import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
struct MainTabsTests {
    @Test func reopeningDuringWelcomeDismissalPlansForTheLatestRegion() async throws {
        let world = WhereFlyoverWorld.preview()
        let welcome = LocationWelcomeModel(
            services: world.session.services,
            preferences: world.session.preferences,
            now: world.session.now,
        )
        var renderedRegion: Region?
        let root = MainTabs(
            session: world.session,
            report: world.report,
            welcome: welcome,
            selection: .locations,
        )
        .modifier(WelcomeRenderProbe(welcome: welcome) { renderedRegion = $0 })
        .whereEnvironment(.isolated(model: world.model, session: world.session))
        try await show(UIHostingController(rootView: root)) { host in
            let view = try #require(host.view)
            let window = try #require(view.window)
            window.layer.speed = 1
            try await waitForAsync { findTabController(in: host) != nil }

            @MainActor func present(_ region: Region) async throws {
                welcome.presentForTesting(region: region)
                let heading = String(localized: .locationWelcomeTitle(region.localizedName))
                let bounds = view.convert(view.bounds, to: nil)
                try await waitForHostedState(heading, in: view) {
                    renderedRegion == region && HostedAccessibility.objects(in: view).contains {
                        $0.accessibilityLabel?.contains(heading) == true
                            && $0.accessibilityFrame.intersects(bounds)
                    }
                }
            }

            try await present(.newYork)
            let replay = String(localized: .locationWelcomeReplayBurst)
            for _ in 0 ..< 2 {
                try await activateHostedButton(replay, in: view) { $0 == replay }
                #expect(welcome.presentation?.region == .newYork)
                #expect(window.rootViewController?.presentedViewController == nil)
            }
            let close = String(localized: .locationWelcomeDismiss)
            try await activateHostedButton(close, in: view) { $0 == close }
            // Reopen as soon as SwiftUI sees the dismissal. Reopening synchronously in the
            // button action could coalesce both updates and skip the removal altogether.
            try await waitForAsync { renderedRegion == nil }
            try await present(.newYork)
            try await present(.france)

            let plan = String(localized: .locationForecastEditStay)
            try await activateHostedButton(plan, in: view) { $0 == plan }
            let presenter = try #require(window.rootViewController)
            defer { presenter.dismiss(animated: false) }
            let destination = Region.france.localizedName
            try await waitForHostedState("Plan stay in \(destination)", in: window) {
                guard let editor = AdaptivePaneTestSupport.presentedController(from: presenter),
                      !editor.isBeingPresented else { return false }
                return HostedAccessibility.objects(in: editor.view).contains {
                    $0.accessibilityLabel?.contains(destination) == true
                        || $0.accessibilityValue == destination
                }
            }
            #expect(welcome.presentation == nil)
        }
    }

    @Test func visitsChangeTheElsewhereRowWithoutRearrangingTabs() async throws {
        let session = PreviewSupport.loadedSession()
        session.preferences.regionWelcomeScope = .none
        try await session.services.setPrimaryRegions([
            PrimaryRegion(region: .california, appearance: nil, order: 0),
        ])
        let root = MainTabs(
            session: session,
            initialDetails: nil,
            selectedYear: PreviewSupport.year,
        )
        .environment(session)
        .environment(PreviewSupport.loadedModel())
        .environment(\.scenePhase, .active)
        .whereBroadwayRoot()
        try await show(UIHostingController(rootView: root)) { host in
            let titles = ["Locations", "Your Year", "Settings"]
            let elsewhere = String(localized: .primaryElsewhere)
            try await waitForUpdateScene { findTabController(in: host)?.tabs.count == titles.count }
            let tabs = try #require(findTabController(in: host))
            #expect(tabs.tabs.map(\.title) == titles)
            #expect(!HostedAccessibility.isVisible(elsewhere, in: host.view))
            let date = PreviewSupport.referenceNow
            try await session.services.journal.addManualDay(
                date: date,
                regions: [.other],
                audit: nil,
            )
            try await waitForHostedState("Elsewhere row for the first visit", in: host.view) {
                HostedAccessibility.isVisible(elsewhere, in: host.view)
            }
            #expect(tabs.tabs.map(\.title) == titles)
            #expect(tabs.selectedIndex == 0)
            try await activateHostedButton(elsewhere, in: host.view) { $0 == elsewhere }
            let other = WhereFormat.regionDaysAccessibility(
                region: Region.other.localizedName,
                days: 1,
            )
            try await activateHostedButton(other, in: host.view) { $0 == other }
            try await waitForUpdateScene {
                guard let sheet = host.presentedViewController else { return false }
                return !sheet.isBeingPresented && sheet.transitionCoordinator == nil
            }
            try await session.services.journal.addManualDay(
                date: date,
                regions: [.california],
                audit: nil,
            )
            try await waitForHostedState("California replaces the last visit", in: host.view) {
                host.presentedViewController == nil
                    && !HostedAccessibility.isVisible(elsewhere, in: host.view)
                    && HostedAccessibility.objects(in: host.view).contains {
                        $0.accessibilityHint == String(localized: .primaryCardCalendarHint)
                    }
            }
            #expect(tabs.tabs.map(\.title) == titles)
            #expect(tabs.selectedIndex == 0)
        }
    }

    @Test func checksWhenTheSceneEntersAndReturnsToTheForeground() async throws {
        let session = PreviewSupport.loadedSession()
        session.preferences.regionWelcomeScope = .none
        let fixture = UpdateSceneFixture()
        let client = UpdateSceneClient(InstallerPreview.catalog(.available))
        let updates = UpdateModel(service: UpdateService(
            installed: InstallerPreview.distribution(),
            preferences: WherePreferences(store: InMemoryKeyValueStore()),
            client: client,
            now: { fixture.now },
        ))
        let root = UpdateSceneHost(fixture: fixture, session: session, updates: updates)
        try await show(UIHostingController(rootView: root)) { _ in
            try await waitForUpdateScene { fixture.renderedPhase == .background }
            #expect(client.fetchCount == 0)
            fixture.phase = .active
            try await waitForUpdateScene { updates.needsAttention }
            #expect(client.fetchCount == 1)
            fixture.phase = .background
            try await waitForUpdateScene { fixture.renderedPhase == .background }
            fixture.now = fixture.now.addingTimeInterval(3600)
            fixture.phase = .active
            try await waitForUpdateScene { client.fetchCount == 2 && !updates.isChecking }
            #expect(updates.needsAttention)
        }
    }
}

/// The host's root value is constructed once. Read the presentation in a mounted
/// body so observation can follow each change, including a brief dismissal.
private struct WelcomeRenderProbe: ViewModifier {
    let welcome: LocationWelcomeModel
    let didRender: (Region?) -> Void

    func body(content: Content) -> some View {
        content.onChange(of: welcome.presentation) { _, presentation in
            didRender(presentation?.region)
        }
    }
}

@MainActor
struct MainTabsTestsDuo {
    @Test func settingsSearchStaysVisibleAcrossFoldLayouts() async throws {
        let world = try await WhereFlyoverWorld.build()
        let state = AdaptivePaneHostState()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            MainTabs(world: world, tab: .settings)
                .whereEnvironment(.isolated(model: world.model, session: world.session))
        })
        host.safeAreaRegions = []
        try await show(host) { controller in
            var enteredQuery = false
            for pose in [
                SnapshotConfiguration.DuoPose.outerPortrait,
                .innerPortrait,
                .tabletop,
                .book,
                .outerPortrait,
            ] {
                try await AdaptivePaneTestSupport.resize(controller, state: state, to: pose)
                let window = try #require(controller.view.window)
                try await waitForAsync {
                    AdaptivePaneTestSupport.descendants(
                        of: window,
                        matching: UISearchTextField.self,
                    )
                    .contains { field in
                        var ancestor: UIView? = field
                        while let view = ancestor {
                            if view.isHidden || view.alpha == 0 {
                                return false
                            }
                            ancestor = view.superview
                        }
                        let frame = field.convert(field.bounds, to: controller.view)
                        return frame.width > 0 && frame.height > 0 && controller.view.bounds
                            .contains(frame)
                    }
                }
                let field = try #require(AdaptivePaneTestSupport.descendants(
                    of: window,
                    matching: UISearchTextField.self,
                ).first { !$0.isHidden && $0.window != nil })
                if !enteredQuery {
                    field.text = "appearance"
                    field.sendActions(for: .editingChanged)
                    enteredQuery = true
                }
                #expect(field.text == "appearance")
            }
        }
    }

    @Test func foldingKeepsOnePresentedEditorAndItsUnsavedDate() async throws {
        let world = try await WhereFlyoverWorld.build()
        let navigation = LocationsView.Navigation(report: world.report)
        let state = AdaptivePaneHostState()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            LocationsView(report: world.report, initialNavigation: navigation)
                .bScrollRestorationScope()
                .whereEnvironment(.isolated(model: world.model, session: world.session))
        })
        host.safeAreaRegions = []
        try await show(host) { controller in
            try await AdaptivePaneTestSupport.resize(
                controller,
                state: state,
                to: .outerPortrait,
            )
            navigation.select(region: .california)
            navigation.planningDestination = .new(.california)
            let root = try #require(controller.view.window?.rootViewController)
            try await waitForAsync {
                AdaptivePaneTestSupport.presentedController(from: root) != nil
            }
            let editor = try #require(AdaptivePaneTestSupport.presentedController(from: root))
            defer { editor.dismiss(animated: false) }
            // A picker can exist before native presentation finishes. Fold the mounted editor
            // after that transition, rather than forcing layout during sheet installation.
            try await waitForAsync {
                !editor.isBeingPresented && editor.transitionCoordinator == nil
                    && !AdaptivePaneTestSupport
                    .descendants(of: editor.view, matching: UIDatePicker.self).isEmpty
            }
            let picker = try #require(AdaptivePaneTestSupport.descendants(
                of: editor.view,
                matching: UIDatePicker.self,
            ).first)
            let draft = CalendarDay(year: world.report.selectedYear, month: 9, day: 8)
                .startOfDay(in: world.report.calendar)
            picker.date = draft
            picker.sendActions(for: .valueChanged)
            for pose in [
                SnapshotConfiguration.DuoPose.innerPortrait,
                .tabletop,
                .outerPortrait,
                .innerLandscape,
                .outerPortrait,
            ] {
                try await AdaptivePaneTestSupport.resize(controller, state: state, to: pose)
                #expect(AdaptivePaneTestSupport.presentedController(from: root) === editor)
                #expect(navigation.selectedRegion == .california)
                #expect(AdaptivePaneTestSupport.descendants(
                    of: editor.view,
                    matching: UIDatePicker.self,
                ).contains {
                    world.report.calendar.isDate($0.date, inSameDayAs: draft)
                })
            }
        }
    }
}
