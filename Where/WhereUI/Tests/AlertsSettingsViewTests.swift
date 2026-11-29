import AccessibilitySnapshotParser
import SwiftUI
import TestHostSupport
import Testing
@testable import WhereUI

@MainActor
struct AlertsSettingsViewTests {
    @Test(arguments: [AlertsSettingsView.Item.issueAlerts, .arrivalNotifications])
    func searchRoutesToTheMatchingAlertsControl(item: AlertsSettingsView.Item) async throws {
        let result = try #require(SettingsCatalog.results(matching: item.title).first {
            $0.focus == SettingsFocus(item)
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
            try await waitForHostedState("Show the focused Alerts control", in: controller.view) {
                HostedAccessibility.isVisible(item.title, in: controller.view)
            }
            #expect(!HostedAccessibility.isVisible(scan, in: controller.view))
        }
    }
}
