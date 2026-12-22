import AccessibilitySnapshotParser
import SwiftUI
import TestHostSupport
import Testing
import WhereCore
@testable import WhereUI

@MainActor
struct ResolutionViewTests {
    @Test func flightSummaryOpensTheFullExplanation() async throws {
        let report = PreviewSupport.flightYearReportModel(state: .completed)
        let resolve = PreviewSupport.flightResolveModel(state: .completed)
        let review = try #require(resolve.reviews.first)
        let date = WhereFormat.resolutionReviewDate(review.day.day, calendar: report.calendar)
        let status = String(localized: .flightStatusCompletedTitle)
        let explanation = String(localized: .flightStatusCompletedDescription)
        let root = ResolutionView(report: report, resolve: resolve).whereBroadwayRoot()

        try await show(UIHostingController(rootView: root)) { host in
            let view = try #require(host.view)
            try await activateHostedButton(date, in: view) { label in
                label.contains(date) && label.contains(status) && !label.contains(explanation)
            }
            try await waitForHostedState("Show the flight explanation", in: view) {
                HostedAccessibility.objects(in: view).contains {
                    $0.accessibilityLabel?.contains(explanation) == true
                }
            }
        }
    }
}
