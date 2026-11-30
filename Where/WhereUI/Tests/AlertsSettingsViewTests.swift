import AccessibilitySnapshotParser
import SwiftUI
import TestHostSupport
import Testing
@testable import WhereUI

@MainActor
struct AlertsSettingsViewTests {
    @Test(arguments: [false, true])
    func noneDisablesArrivalsAndRestoringScopeKeepsTheSavedChoice(saved: Bool) async throws {
        let session = PreviewSupport.loadedSession()
        session.preferences.remindersEnabled = false
        session.preferences.summaryEnabled = false
        session.preferences.issueAlertsEnabled = false
        session.preferences.arrivalNotificationsEnabled = saved
        await session.services.regionArrivals.setScope(.none)
        let model = RemindersSettingsModel(session: session)
        let item = AlertsSettingsView.Item.arrivalNotifications
        let root = NavigationStack {
            AlertsSettingsView(reminders: model, focus: SettingsFocus(item))
        }
        .whereBroadwayRoot()

        try await show(UIHostingController(rootView: root)) { controller in
            let parser = AccessibilityHierarchyParser()
            let recovery = String(localized: .settingsRemindersOpenSettings)
            let explanation = String(localized: .settingsArrivalNotificationsNone)
            try await waitForHostedState(
                "Arrival switch is disabled with scope guidance",
                in: controller.view,
            ) {
                let rows = parser.parseAccessibilityHierarchy(
                    in: controller.view,
                    rotorResultLimit: 0,
                )
                .flattenToElements()
                return rows.contains { $0.label == item.title && $0.traits.contains(.notEnabled) }
                    && rows.contains { $0.label == explanation }
                    && !rows.contains { $0.label == recovery }
            }
            model.arrivalNotificationsEnabled = !saved
            #expect(session.preferences.arrivalNotificationsEnabled == saved)

            await session.services.regionArrivals.setScope(.tracked)
            try await waitForHostedState(
                "Arrival switch and permission recovery follow the saved choice",
                in: controller.view,
            ) {
                let rows = parser.parseAccessibilityHierarchy(
                    in: controller.view,
                    rotorResultLimit: 0,
                )
                .flattenToElements()
                return rows.contains { $0.label == item.title && !$0.traits.contains(.notEnabled) }
                    && rows.contains { $0.label == recovery } == saved
                    && !rows.contains { $0.label == explanation }
            }
            #expect(model.arrivalNotificationsEnabled == saved)
        }
    }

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
