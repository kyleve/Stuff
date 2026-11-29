import AccessibilitySnapshotParser
import SwiftUI
import TestHostSupport
import Testing
@testable import WhereUI

@MainActor
struct AlertsSettingsViewTests {
    @Test func searchRoutesIssueAlertsBackToTheAlertsControls() async throws {
        let issueAlerts = AlertsSettingsView.Item.issueAlerts
        let result = try #require(SettingsCatalog.results(matching: issueAlerts.title).first {
            $0.focus == SettingsFocus(issueAlerts)
        })
        let navigation = SettingsView.Navigation()
        let root = SettingsView(
            report: PreviewSupport.loadedYearReportModel(),
            navigation: navigation,
            initialRoute: SettingsRoute(.dataResolution),
        )
        .environment(PreviewSupport.loadedSession())
        .environment(PreviewSupport.loadedModel())
        .whereBroadwayRoot()

        try await show(UIHostingController(rootView: root)) { controller in
            let scan = DataResolutionSettingsView.Item.findIssues.title
            try await waitForHostedState("Open Data resolution", in: controller.view) {
                HostedAccessibility.isVisible(scan, in: controller.view)
            }
            navigation.selectedRoute = SettingsRoute(result)
            try await waitForHostedState("Show Issue alerts", in: controller.view) {
                HostedAccessibility.isVisible(issueAlerts.title, in: controller.view)
            }
            #expect(!HostedAccessibility.isVisible(scan, in: controller.view))
        }
    }
}
