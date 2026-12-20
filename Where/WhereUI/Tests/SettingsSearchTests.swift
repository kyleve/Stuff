import AccessibilitySnapshotParser
import SwiftUI
import TestHostSupport
import Testing
import WhereCore
import WherePresentation
@testable import WhereUI

/// Covers the decentralized settings search index: that every group is
/// registered, tokens can't collide, and queries match on title and keywords.
@MainActor
struct SettingsSearchTests {
    @Test func sidebarUsesItsHostsCurrentNavigation() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let session = PreviewSupport.loadedSession()
        let model = PreviewSupport.loadedModel()
        @MainActor func sidebar(_ navigation: SettingsView.Navigation) -> some View {
            NavigationStack {
                SettingsContent(report: report, navigation: navigation)
            }
            .environment(session)
            .environment(model)
            .whereBroadwayRoot()
        }
        let firstTitle = AlertsSettingsView.Item.dailyReminder.title
        let replacementTitle = AlertsSettingsView.Item.arrivalNotifications.title
        let first = SettingsView.Navigation()
        first.searchText = firstTitle
        let replacement = SettingsView.Navigation()
        replacement.searchText = replacementTitle
        try await show(UIHostingController(rootView: sidebar(first))) { controller in
            try await waitForHostedState("Show the original result", in: controller.view) {
                HostedAccessibility.objects(in: controller.view).contains {
                    $0.accessibilityLabel?.hasPrefix(firstTitle) == true
                }
            }
            controller.rootView = sidebar(replacement)
            try await waitForHostedState("Show the replacement result", in: controller.view) {
                HostedAccessibility.objects(in: controller.view).contains {
                    $0.accessibilityLabel?.hasPrefix(replacementTitle) == true
                }
            }
        }
    }

    @Test func everyDestinationIsRegistered() {
        let registered = Set(SettingsCatalog.results.map(\.destination))
        #expect(registered == Set(SettingsDestination.allCases))
    }

    @Test func everyDestinationAppearsInExactlyOneListSection() {
        let grouped = SettingsListSection.allCases.flatMap(\.destinations)
        // Full coverage, and no destination placed in two blocks.
        #expect(Set(grouped) == Set(SettingsDestination.allCases))
        #expect(grouped.count == SettingsDestination.allCases.count)
    }

    @Test func demoModeHidesOnlyTheGroupsThatReachPastIt() {
        let hidden = SettingsDestination.allCases.filter { !$0.isAvailableInDemoMode }
        #expect(Set(hidden) == [
            .data,
            .appearance,
            .privacyDiagnostics,
            .cloudSyncStatus,
            .updates,
        ])
    }

    @Test func updatesRequireAnEligibleBuildAndStayOutOfDemo() {
        #expect(SettingsDestination.updates.isAvailable(isInDemoMode: false, updatesEnabled: true))
        #expect(!SettingsDestination.updates.isAvailable(
            isInDemoMode: false,
            updatesEnabled: false,
        ))
        #expect(!SettingsDestination.updates.isAvailable(isInDemoMode: true, updatesEnabled: true))
    }

    @Test func focusTokensAreUnique() {
        let focuses = SettingsCatalog.results.map(\.focus)
        #expect(Set(focuses).count == focuses.count)
    }

    @Test func blankQueryMatchesNothing() {
        #expect(SettingsCatalog.results(matching: "").isEmpty)
        #expect(SettingsCatalog.results(matching: "   ").isEmpty)
    }

    @Test func matchesOnTitle() {
        let results = SettingsCatalog.results(matching: String(localized: .settingsBackupExport))
        #expect(results.contains { $0.destination == .data })
    }

    @Test func matchesOnKeyword() {
        // "gps" is a keyword for device recording, data resolution, and the
        // Appearance dot toggle, but not part of their titles.
        let results = SettingsCatalog.results(matching: "gps")
        let destinations = Set(results.map(\.destination))
        #expect(destinations.contains(.devices))
        #expect(destinations.contains(.dataResolution))
        #expect(destinations.contains(.appearance))
    }

    @Test(arguments: WhereTheme.allCases)
    func themeNamesFocusTheAppearancePicker(theme: WhereTheme) {
        #expect(SettingsCatalog.results(matching: theme.title).contains {
            $0.destination == .appearance
                && $0.focus == SettingsFocus(AppearanceSettingsView.Item.theme)
        })
    }

    @Test func matchesLocationForecastVisibilityOnEstimateKeyword() {
        let results = SettingsCatalog.results(matching: "estimate")

        #expect(results.contains {
            $0.destination == .appearance
                && $0.title == String(localized: .settingsAppearanceLocationForecastsToggle)
        })
    }

    @Test func arrivalNotificationsSearchFocusesTheAlertsSwitch() {
        let item = AlertsSettingsView.Item.arrivalNotifications
        let results = SettingsCatalog.results(matching: "arrival")
        #expect(results.contains { $0.destination == .alerts && $0.focus == SettingsFocus(item) })
    }

    @Test(arguments: ["iCloud", "sync", "local storage"])
    func storageSearchFocusesTheReadOnlySyncRow(query: String) {
        #expect(SettingsCatalog.results(matching: query).contains {
            $0.destination == .data && $0.focus == SettingsFocus(DataSettingsView.Item.cloudSync)
        })
    }

    @Test func syncSearchTargetsTheAccountAndEachDirection() {
        let queries: [(String, CloudSyncStatusView.Item)] = [
            ("iCloud", .account),
            ("download", .download),
            ("upload", .upload),
        ]
        for (query, item) in queries {
            #expect(SettingsCatalog.results(matching: query).contains {
                $0.destination == .cloudSyncStatus && $0.focus == SettingsFocus(item)
            })
        }
    }

    @Test(arguments: [false, true])
    func syncSearchOpensTheDetailAndReturnsToResults(regularWidth: Bool) async throws {
        let navigation = SettingsView.Navigation()
        let upload = CloudSyncStatusView.Item.upload
        let account = CloudSyncStatusView.Item.account.title
        navigation.searchText = upload.title
        let root = SettingsView(
            report: PreviewSupport.loadedYearReportModel(),
            initialNavigation: navigation,
        )
        .environment(PreviewSupport.loadedSession())
        .environment(PreviewSupport.loadedModel())
        .whereBroadwayRoot()
        let host = UIHostingController(rootView: root)
        host.traitOverrides.horizontalSizeClass = regularWidth ? .regular : .compact
        host.traitOverrides.verticalSizeClass = .regular
        try await show(host) { controller in
            if regularWidth {
                controller.view.frame.size = CGSize(width: 1024, height: 768)
                controller.view.layoutIfNeeded()
            }
            try await activateHostedButton(upload.title, in: controller.view) {
                $0.hasPrefix(upload.title)
            }
            try await waitForHostedState("Open iCloud Sync Status", in: controller.view) {
                navigation.selectedRoute?.focus == SettingsFocus(upload)
                    && HostedAccessibility.isVisible(account, in: controller.view)
            }
            navigation.selectedRoute = nil
            navigation.compactColumn = .sidebar
            try await waitForHostedState("Return to the upload result", in: controller.view) {
                !HostedAccessibility.isVisible(account, in: controller.view)
                    && HostedAccessibility.objects(in: controller.view).contains {
                        $0.accessibilityLabel?.hasPrefix(upload.title) == true
                            && $0.accessibilityTraits.contains(.button)
                    }
            }
        }
    }

    @Test func matchesLocationWelcomeVisibilityOnGreetingKeyword() {
        let results = SettingsCatalog.results(matching: "greeting")

        #expect(results.contains {
            $0.destination == .regions
                && $0.focus == SettingsFocus(RegionsSettingsView.Item.welcome)
        })
    }

    @Test func matchesTheRankingAnimationLabOnMotionKeyword() {
        let results = SettingsCatalog.results(matching: "overtake")

        #expect(results.contains {
            $0.destination == .appearance
                && $0.title == String(localized: .rankingAnimationTitle)
        })
    }

    @Test func matchesTheAboutScreenOnALicenseKeyword() {
        // "license" is nowhere in a section title, so this only passes if the
        // About screen's keywords are registered.
        let results = SettingsCatalog.results(matching: "license")
        #expect(results.contains { $0.destination == .about })
    }

    @Test func dataResolutionFollowsAlertsAndStoragePrecedesExploreFeatures() throws {
        #expect(SettingsListSection.notifications.destinations == [.alerts, .dataResolution])
        #expect(SettingsListSection.storage.destinations == [
            .data,
            .privacyDiagnostics,
            .cloudSyncStatus,
        ])
        let sections = SettingsListSection.allCases
        let storage = try #require(sections.firstIndex(of: .storage))
        let explore = try #require(sections.firstIndex(of: .exploreFeatures))
        #expect(explore == storage + 1)
    }

    @Test(arguments: DataResolutionSettingsView.Item.allCases)
    func dataResolutionSearchFocusesTheOwningRow(item: DataResolutionSettingsView.Item) throws {
        let result = try #require(SettingsCatalog.results(matching: item.title).first {
            $0.focus == SettingsFocus(item)
        })
        #expect(SettingsRoute(result).destination == .dataResolution)
    }

    @Test(arguments: ["crash", "session replay", "remote", "metadata"])
    func diagnosticChoicesAreSearchable(query: String) {
        let results = SettingsCatalog.results(matching: query)

        #expect(results.contains { $0.destination == .privacyDiagnostics })
    }

    @Test func matchesFeatureExplorersOnTheirPlatformKeywords() {
        let automation = SettingsCatalog.results(matching: "automation")
        let accessory = SettingsCatalog.results(matching: "accessory")
        let boardingPass = SettingsCatalog.results(matching: "boarding pass")
        let drift = SettingsCatalog.results(matching: "drift")
        let emoji = SettingsCatalog.results(matching: "emoji")
        let pace = SettingsCatalog.results(matching: "pace")
        #expect(automation.contains { $0.destination == .siri })
        #expect(accessory.contains { $0.destination == .widgets })
        #expect(boardingPass.contains { $0.destination == .shareEvidence })
        #expect(drift.contains { $0.destination == .insightsAccuracy })
        #expect(emoji.contains { $0.destination == .personalization })
        #expect(pace.contains { $0.destination == .estimatedTime })
    }

    @Test func estimatedTimePrecedesInsightsAndAccuracy() throws {
        let destinations = SettingsListSection.exploreFeatures.destinations
        let estimatedTime = try #require(destinations.firstIndex(of: .estimatedTime))
        let insights = try #require(destinations.firstIndex(of: .insightsAccuracy))

        #expect(estimatedTime < insights)
    }

    @Test func discoveryFollowsTheUserWorkflow() {
        #expect(SettingsListSection.exploreFeatures.destinations == [
            .placesYear,
            .recording,
            .estimatedTime,
            .insightsAccuracy,
            .shareEvidence,
            .siri,
            .widgets,
            .personalization,
            .privacyBackups,
        ])
        let availableInDemo = SettingsListSection.exploreFeatures.destinations
            .allSatisfy(\.isAvailableInDemoMode)
        #expect(availableInDemo)
    }

    @Test func newGuideSearchResultsFocusTheirOwningSection() throws {
        let timeline = try #require(SettingsCatalog.results(matching: "journey").first {
            $0.focus == SettingsFocus(PlacesYearFeaturesView.Item.timeline)
        })
        let manual = try #require(SettingsCatalog.results(matching: "manual").first {
            $0.destination == .recording
        })
        let restore = try #require(SettingsCatalog.results(matching: "restore").first {
            $0.destination == .privacyBackups
        })
        #expect(SettingsRoute(timeline).destination == .placesYear)
        #expect(SettingsRoute(timeline)
            .focus == SettingsFocus(PlacesYearFeaturesView.Item.timeline))
        #expect(SettingsRoute(manual).focus == SettingsFocus(RecordingFeaturesView.Item.manual))
        #expect(SettingsRoute(restore)
            .focus == SettingsFocus(PrivacyBackupsFeaturesView.Item.restore))
    }

    @Test func refreshedGuidesExposeTheirNewTopics() {
        #expect(SettingsCatalog.results(matching: "reminder")
            .contains { $0.destination == .insightsAccuracy })
        #expect(SettingsCatalog.results(matching: "theme")
            .contains { $0.destination == .personalization })
        #expect(SettingsCatalog.results(matching: "Timeline")
            .contains { $0.destination == .estimatedTime })
    }

    @Test func focusedRouteCarriesTheResultsDestinationAndFocus() throws {
        let result = try #require(SettingsCatalog.results.first)
        let route = SettingsRoute(result)
        #expect(route.destination == result.destination)
        #expect(route.focus == result.focus)
    }

    @Test func groupRouteHasNoFocus() {
        #expect(SettingsRoute(.devices).focus == nil)
    }
}
