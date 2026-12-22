import AccessibilitySnapshotParser
import BroadwayCore
import BroadwayUI
import SwiftUI
import TestHostSupport
import Testing
import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
@Suite(.serialized)
struct LocationsFlightNoticeTests {
    /// Leave room for repeated SwiftUI graph-update copies on a device's stack.
    @Test func bodyStaysWithinStackBudget() {
        #expect(MemoryLayout<LocationsFlightNotice.Body>.size < 16384)
    }

    @Test(arguments: [false, true])
    func reopeningDuringRemovalKeepsOneActionForTheLatestReview(reduceMotion: Bool) async throws {
        let report = PreviewSupport.flightYearReportModel(state: .stale)
        var opened: [GPSCorrectionReview] = []
        let root = LocationsStateView(
            report: report,
            planningAction: {},
            openReview: { opened.append($0) },
        )
        .bTraitOverrides { _, overrides in
            overrides.accessibility = BAccessibility(isReduceMotionEnabled: reduceMotion)
        }
        .whereBroadwayRoot()
        try await show(UIHostingController(rootView: root)) { host in
            let view = try #require(host.view)
            view.window?.layer.speed = 1
            let hint = String(localized: .flightStatusOpenReview)
            @MainActor func notices() -> [NSObject] {
                HostedAccessibility.objects(in: view).filter { $0.accessibilityHint == hint }
            }
            let waiting = String(localized: .flightStatusWaitingTitle)
            try await waitForHostedState(waiting, in: view) {
                notices().first?.accessibilityLabel?.contains(waiting) == true
            }
            #expect(notices().first?.accessibilityLabel?.contains("From California") == true)

            // The fixture's last observation is two hours old. Reopen as soon as
            // the outgoing control yields focus, while the same flight can still be leaving.
            for _ in 0 ..< 2 {
                report.flightNoticeDuration = .hour1
                try await waitForHostedState("Notice expired", in: view) { notices().isEmpty }
                report.flightNoticeDuration = .hours3
                try await waitForHostedState("Notice restored", in: view) { notices().count == 1 }
            }

            let update = PreviewSupport.flightScan(state: .ready)
            report.setDataIssueScan(update)
            let ready = String(localized: .flightStatusReadyTitle)
            try await activateHostedButton(ready, in: view) { $0.contains(ready) }
            try await waitForAsync { !opened.isEmpty }
            #expect(opened == update.reviews)
            #expect(notices().count == 1)
            let label = try #require(notices().first?.accessibilityLabel)
            #expect(label.contains(String(localized: .flightStatusReadyDescription)))
            #expect(label.contains("From California to New York"))
        }
    }
}
