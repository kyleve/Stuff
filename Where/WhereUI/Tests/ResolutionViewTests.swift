import AccessibilitySnapshotParser
import SwiftUI
import TestHostSupport
import Testing
@_spi(Testing) import WhereCore
@_spi(Testing) @testable import WhereUI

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

    enum ResultSequence: CaseIterable {
        case empty
        case remainingWorkThenEmpty
        case failureThenEmpty

        @MainActor
        func publish(to report: YearReportModel) {
            switch self {
                case .empty: break
                case .remainingWorkThenEmpty:
                    report.setDataIssueScan(ResolutionTestSupport.scan(
                        issues: [ResolutionTestSupport.change],
                    ))
                case .failureThenEmpty:
                    report.setDataIssueScanFailure(SampleReadFailure())
            }
            report.setDataIssueScan(ResolutionTestSupport.scan())
        }
    }

    @Test(arguments: ResultSequence.allCases)
    func swipeWaitsForTheFirstFreshScan(sequence: ResultSequence) async throws {
        try await withResolutionSheet { sheet, report, resolve, store, _ in
            let stamp = try #require(resolve.stamp)
            let reads = await store.sampleReadCount
            let dismiss = String(localized: .resolutionDismiss)
            let action = try #require(HostedAccessibility.objects(in: sheet.view)
                .compactMap(\.accessibilityCustomActions)
                .joined().first { $0.name == dismiss })
            if let handler = action.actionHandler {
                try #require(handler(action))
            } else {
                let target = try #require(action.target as? NSObject)
                _ = target.perform(action.selector, with: action)
            }
            try await waitForAllClear(in: sheet.view)
            #expect(try await store.dismissedIssueIDs() == [ResolutionTestSupport.change.id])
            #expect(stamp.lastPress == nil)
            sequence.publish(to: report)
            try await checkPress(stamp, sequence: sequence, in: sheet.view)
            #expect(await store.sampleReadCount == reads)
        }
    }

    @Test(arguments: ResultSequence.allCases)
    func nestedSaveWaitsForTheEmptyRoot(sequence: ResultSequence) async throws {
        try await withResolutionSheet { sheet, report, resolve, store, displayed in
            let stamp = try #require(resolve.stamp)
            let issue = ResolutionTestSupport.change
            let title = WhereFormat.resolutionAbruptRowTitle(
                earlier: issue.earlierDay.regions,
                later: issue.laterDay.regions,
            )
            try await activateHostedButton(title, in: sheet.view) { $0.contains(title) }
            let relabel = String(localized: .resolutionAbruptDetailRelabelEarlier)
            try await activateHostedButton(relabel, in: sheet.view) { $0 == relabel }
            let save = String(localized: .manualSave)
            try await activateHostedButton(save, in: sheet.view) { $0 == save }
            let stack = try #require(navigation(in: sheet))
            try await waitForHostedState("Saved and back at travel day detail", in: sheet.view) {
                stack.viewControllers.count == 2 && stack.transitionCoordinator == nil
                    && HostedAccessibility.isVisible(relabel, in: sheet.view)
            }
            let corrected = try #require(try await store.allManualDays().first)
            #expect(corrected.day == issue.earlierDay.day)
            #expect(corrected.regions == [.california, .newYork])
            sequence.publish(to: report)
            let revision = try #require(report.dataIssueScan?.revision)
            try await waitForHostedState("Scan rendered behind travel day detail", in: sheet.view) {
                displayed.revision == revision
            }
            #expect(stamp.lastPress == nil)
            #expect((stamp.ready != nil) == (sequence == .empty))
            stack.popViewController(animated: false)
            try await waitForAllClear(in: sheet.view)
            try await checkPress(stamp, sequence: sequence, in: sheet.view)
        }
    }

    private func navigation(in controller: UIViewController) -> UINavigationController? {
        if let stack = controller as? UINavigationController {
            return stack
        }
        return controller.children.lazy.compactMap { navigation(in: $0) }.first
    }

    private func checkPress(
        _ stamp: ResolutionStamp,
        sequence: ResultSequence,
        in view: UIView,
    ) async throws {
        if sequence == .empty {
            try await waitForHostedState("One confirmed press", in: view) {
                stamp.lastPress != nil
            }
        } else {
            #expect(stamp.lastPress == nil)
        }
        #expect(stamp.ready == nil)
    }

    private func waitForAllClear(in view: UIView) async throws {
        let title = String(localized: .resolutionEmptyTitle)
        let detail = String(localized: .resolutionEmptyDescription)
        try await waitForHostedState("Visible All clear with Done", in: view) {
            let labels = HostedAccessibility.objects(in: view).compactMap(\.accessibilityLabel)
            return labels.contains { $0.contains(title) }
                && labels.contains { $0.contains(detail) }
                && labels.contains(String(localized: .commonDone))
        }
    }

    private func withResolutionSheet(
        perform: (
            UIViewController,
            YearReportModel,
            ResolveModel,
            TestStore,
            DisplayedScan
        ) async throws -> Void,
    ) async throws {
        let store = try TestStore()
        let issue = ResolutionTestSupport.change
        let now = issue.laterDay.startOfDay(in: Calendar(identifier: .gregorian))
        let services = FlightReviewTestSupport.services(store: store, now: now)
        let report = YearReportModel(
            services: services,
            selectedYear: issue.sortKey.year,
            preferences: makePreferences(),
            now: { now },
        )
        await report.refresh()
        report.setDataIssueScan(ResolutionTestSupport.scan(issues: [issue]))
        let resolve = ResolveModel(services: services, source: report)
        let displayed = DisplayedScan()
        let root = SheetHost(displayed: displayed, report: report, resolve: resolve)
            .whereBroadwayRoot()
        try await show(UIHostingController(rootView: root)) { host in
            try await waitForHostedState("Presented Resolve sheet", in: host.view) {
                guard let sheet = host.presentedViewController else { return false }
                return !sheet.isBeingPresented && sheet.transitionCoordinator == nil
                    && sheet.view.window != nil
            }
            let sheet = try #require(host.presentedViewController)
            defer { sheet.dismiss(animated: false) }
            let title = WhereFormat.resolutionAbruptRowTitle(
                earlier: issue.earlierDay.regions,
                later: issue.laterDay.regions,
            )
            try await waitForHostedState("Active Resolve with an issue", in: sheet.view) {
                resolve.stamp != nil && HostedAccessibility.objects(in: sheet.view).contains {
                    $0.accessibilityLabel?.contains(title) == true
                }
            }
            try await perform(sheet, report, resolve, store, displayed)
        }
    }
}

@MainActor
private final class DisplayedScan {
    var revision: UUID?
}

private struct SheetHost: View {
    let displayed: DisplayedScan
    let report: YearReportModel
    let resolve: ResolveModel
    @State private var presented = true

    var body: some View {
        Color.clear.sheet(isPresented: $presented) {
            ResolutionView(report: report, resolve: resolve)
                .environment(\.scenePhase, .active)
                .onChange(of: report.dataIssueScan?.revision) { _, value in
                    displayed.revision = value
                }
        }
    }
}
