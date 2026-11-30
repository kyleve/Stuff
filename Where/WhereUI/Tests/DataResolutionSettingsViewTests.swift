import AccessibilitySnapshotParser
import SwiftUI
import TestHostSupport
import Testing
import WhereCore
@testable import WhereUI

@MainActor
struct DataResolutionSettingsViewTests {
    @Test func manualScanDisplaysTheBadgeCountUntilTheThresholdChanges() async throws {
        let session = PreviewSupport.loadedSession()
        let report = YearReportModel(services: session.services, preferences: session.preferences)
        let find = DataResolutionSettingsView.Item.findIssues
        let result = try #require(SettingsCatalog.results(matching: find.title).first {
            $0.focus == SettingsFocus(find)
        })
        let root = SettingsView(report: report, initialRoute: SettingsRoute(result))
            .environment(session)
            .environment(PreviewSupport.loadedModel())
            .whereBroadwayRoot()

        try await show(UIHostingController(rootView: root)) { controller in
            let before = report.dataIssueScanInputs.manualScanTrigger
            try await activateHostedButton(find.title, in: controller.view) { $0 == find.title }
            try await waitForHostedState("Show manual scan result", in: controller.view) {
                report.dataIssueScanInputs.manualScanTrigger != before &&
                    hasScanResult(
                        WhereFormat.settingsFindIssuesResult(count: report.dataIssueCount),
                        in: controller.view,
                    )
            }
            let displayed = WhereFormat.settingsFindIssuesResult(count: report.dataIssueCount)
            report.driftThreshold = report.driftThreshold == .km1 ? .km5 : .km1
            try await waitForHostedState(
                "Clear result for previous threshold",
                in: controller.view,
            ) {
                !hasScanResult(displayed, in: controller.view)
            }
        }
    }

    /// Native Forms retain recycled cells. Inspect the rows currently reachable to VoiceOver.
    private func hasScanResult(_ label: String, in view: UIView) -> Bool {
        AccessibilityHierarchyParser().parseAccessibilityHierarchy(in: view, rotorResultLimit: 0)
            .flattenToElements().contains { $0.description.hasPrefix(label) }
    }
}
