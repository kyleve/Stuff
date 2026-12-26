import AccessibilitySnapshotParser
import SwiftUI
import TestHostSupport
import Testing
import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
@Suite(.serialized)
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

    @Test func openDayFollowsMembershipAndSurvivesIssueReplacement() async throws {
        let report = PreviewSupport.pairedFlightReport(matched: false)
        let resolve = ResolveModel(services: report.services, source: report)
        let review = try #require(resolve.reviews.first)
        let date = WhereFormat.resolutionReviewDate(review.day.day, calendar: report.calendar)
        let waiting = String(localized: .flightStatusWaitingTitle)
        let shared = String(localized: .flightStatusSharedArrivalDescription)
        let root = ResolutionView(report: report, resolve: resolve).whereBroadwayRoot()
        try await show(UIHostingController(rootView: root)) { host in
            let view = try #require(host.view)
            @MainActor func open(_ status: String) async throws {
                try await activateHostedButton(date, in: view) {
                    $0.contains(date) && $0.contains(status)
                }
            }
            @MainActor func waitForDetail(_ text: String) async throws {
                try await waitForHostedState(text, in: view) {
                    HostedAccessibility.objects(in: view).contains {
                        $0.accessibilityLabel?.contains(text) == true
                    }
                }
            }
            try await open(waiting)
            try await waitForDetail(String(localized: .flightStatusWaitingDescription))
            let navigation = try #require(pushedNavigation(in: host))
            try await waitForAsync { navigation.transitionCoordinator == nil }
            let detail = try #require(navigation.topViewController)

            // The review and totals are unchanged. Only the shared journey differs.
            let matched = PreviewSupport.pairedFlightScan()
            try #require(matched.reviews == [review])
            report.setDataIssueScan(matched)
            try await waitForDetail(shared)
            try await waitForDetail(String(localized: .flightReviewRecordingWaiting))
            try await waitForDetail(String(localized: .flightReviewRecordingConfirmed))
            #expect(navigation.topViewController === detail)

            report.setDataIssueScan(PreviewSupport.pairedFlightScan(ready: true))
            try await waitForDetail(String(localized: .flightStatusReadyDescription))
            #expect(navigation.topViewController === detail)
            navigation.popViewController(animated: false)
            try await waitForAsync {
                navigation.viewControllers.count == 1 && navigation.transitionCoordinator == nil
            }
            try await open(String(localized: .flightStatusReadyTitle))
            try await waitForDetail(String(localized: .flightStatusReadyDescription))
            let issue = try #require(resolve.dataIssues.first)
            await resolve.dismiss(issue)
            try await waitForDetail(shared)

            report.setDataIssueScan(PreviewSupport.pairedFlightScan(matched: false))
            try await waitForDetail(String(localized: .flightStatusWaitingDescription))
            #expect(navigation.viewControllers.count == 2)
        }
    }

    private func pushedNavigation(in controller: UIViewController) -> UINavigationController? {
        if let navigation = controller as? UINavigationController,
           navigation.viewControllers.count > 1
        {
            return navigation
        }
        return controller.children.lazy.compactMap { pushedNavigation(in: $0) }.first
    }
}
