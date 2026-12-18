import AccessibilitySnapshotParser
import BroadwayCore
import BroadwayUI
import RegionKit
import SwiftUI
import TestHostSupport
import Testing
@_spi(Testing) import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
@Suite(.serialized)
struct LocationsFlightNoticeTests {
    /// Leave room for repeated SwiftUI graph-update copies on a device's stack.
    @Test func bodyStaysWithinStackBudget() {
        #expect(MemoryLayout<LocationsFlightNotice.Body>.size < 16384)
    }

    @Test func sameSecondPointActionsIdentifyTheConfirmingDevice() async throws {
        let report = PreviewSupport.pairedFlightReport(ready: true)
        let review = try #require(report.liveFlightReview)
        let model = FlightReviewModel(review: review, report: report)
        let sample = try #require(model.editedPoints.first?.sample)
        let points = model.recordedPoints.filter { $0.point.sample.timestamp == sample.timestamp }
        try #require(points.count == 2)
        let root = VStack {
            ForEach(points) { point in
                FlightReviewPointRow(
                    point: point,
                    deviceLabel: model.deviceLabel(for: point.point),
                    select: model.selectPointCorrection,
                )
            }
        }.whereBroadwayRoot()
        try await show(UIHostingController(rootView: root)) { host in
            let local = String(localized: .flightStatusDeviceCurrent)
            let remote = String(localized: .flightStatusDeviceNamed("Travel phone"))
            let action = String(localized: .flightReviewPointInclude)
            try await waitForHostedState("Both point sources", in: host.view) {
                let labels = HostedAccessibility.objects(in: host.view)
                    .compactMap(\.accessibilityLabel)
                return labels.contains { $0.contains(local) } && labels
                    .contains { $0.contains(remote) }
            }
            let buttons = HostedAccessibility.objects(in: host.view).filter {
                $0.accessibilityTraits.contains(.button) && $0.accessibilityLabel?
                    .contains(action) == true
            }
            try #require(buttons.count == 1)
            let label = try #require(buttons.first?.accessibilityLabel)
            #expect(label.contains(remote))
            #expect(!label.contains(local))
            try await activateHostedButton(action, in: host.view) { $0 == label }
            #expect(model.pointConfirmation?.sampleID == sample.id)
        }
    }

    @Test func arrivalWhileOpenAllowsOnlyTheConfirmingPhonesEditsAndReopens() async throws {
        let world = try await WhereFlyoverWorld.build()
        let store = try TestStore()
        let now = FlightReviewTestSupport.date(hour: 18)
        let report = YearReportModel(
            services: FlightReviewTestSupport.services(store: store, now: now),
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        try await FlightReviewTestSupport.seed(into: store, includeArrival: false)
        try await store.perform {
            try await store.add(sample: LocationSample(
                timestamp: FlightReviewTestSupport.date(hour: 17.5),
                coordinate: FlightReviewTestSupport.destination,
                horizontalAccuracy: 20,
                source: .gpsSignificantChange,
                recordingDeviceID: CurrentRecordingDevice.preview.id,
            ))
        }
        let original = try await store.allSamples()
        await report.refresh()
        await report.rescanForIssues()
        let initial = try #require(report.liveFlightNotice)
        try #require(initial.journey.isPending)
        let root = LocationsView(report: report)
            .whereEnvironment(.isolated(model: world.model, session: world.session))
            .bScrollRestorationScope()
        try await show(UIHostingController(rootView: root)) { host in
            host.view.window?.layer.speed = 1
            @MainActor func openNotice() async throws -> UIViewController {
                let hint = String(localized: .flightStatusOpenReview)
                var banner: NSObject?
                try await waitForHostedState("Flight notice", in: host.view) {
                    banner = HostedAccessibility.objects(in: host.view).first {
                        $0.accessibilityHint == hint
                    }
                    return banner != nil
                }
                let label = try #require(banner?.accessibilityLabel)
                try await activateHostedButton(label, in: host.view) { $0 == label }
                try await waitForAsync {
                    guard let sheet = host.presentedViewController else { return false }
                    return !sheet.isBeingPresented && sheet.transitionCoordinator == nil
                }
                return try #require(host.presentedViewController)
            }
            let sheet = try await openNotice()
            let remote = PreviewSupport.secondFlightDevice
            let extra = original.map { ($0.timestamp, $0.coordinate) } + [5, 10].map { minute in
                (
                    FlightReviewTestSupport.date(hour: 17.5 + Double(minute) / 60),
                    FlightReviewTestSupport.destination
                )
            }
            try await store.perform {
                for (timestamp, coordinate) in extra {
                    try await store.add(sample: LocationSample(
                        timestamp: timestamp,
                        coordinate: coordinate,
                        horizontalAccuracy: 20,
                        source: .gpsSignificantChange,
                        recordingDeviceID: remote,
                    ))
                }
            }
            await report.rescanForIssues()
            let shared = try #require(report.liveFlightNotice)
            #expect(shared.review.id == initial.review.id)
            try #require(shared.journey.members.count == 2)
            let proposal = try #require(shared.review.proposal)
            let arrival = String(localized: .flightStatusArrivalTitle)
            try await waitForHostedState("Shared arrival before Apply", in: sheet.view) {
                HostedAccessibility.objects(in: sheet.view).contains {
                    $0.accessibilityLabel?.contains(arrival) == true
                }
            }
            let edited = Set(proposal.edits.map(\.sampleID))
            #expect(edited.isDisjoint(with: original.map(\.id)))
            let presentation = FlightReviewPresentation(
                review: shared.review,
                journeys: [shared.journey],
            )
            #expect(presentation.map.routes.count == 2)
            let confirmed = String(localized: .flightReviewRecordingConfirmed)
            let waiting = String(localized: .flightReviewRecordingWaiting)
            try await waitForHostedState("Two device summaries", in: sheet.view) {
                let labels = HostedAccessibility.objects(in: sheet.view)
                    .compactMap(\.accessibilityLabel)
                return labels.contains { $0.contains(confirmed) } && labels
                    .contains { $0.contains(waiting) }
            }
            let apply = String(localized: .flightReviewApply)
            try await waitForHostedState("Scroll to Apply", in: sheet.view) {
                guard let list = Self.reviewList(in: sheet.view) else { return false }
                list.setContentOffset(
                    CGPoint(x: 0, y: max(
                        0,
                        list.contentSize.height - list.bounds.height
                            + list.adjustedContentInset.bottom,
                    )),
                    animated: false,
                )
                return HostedAccessibility.objects(in: list).contains {
                    $0.accessibilityLabel?.contains(apply) == true
                }
            }
            try await activateHostedButton(apply, in: sheet.view) { $0.contains(apply) }
            try await waitForAsync { host.presentedViewController == nil }
            let revisions = try await store.allSampleAttributionRevisions()
            #expect(Set(revisions.map(\.sampleID)) == edited)
            let reopened = try await openNotice()
            let title = String(localized: .flightStatusArrivalTitle)
            try await waitForHostedState("One shared arrival", in: reopened.view) {
                HostedAccessibility.objects(in: reopened.view).filter {
                    $0.accessibilityLabel?.contains(title) == true
                }.count == 1
            }
            #expect(report.liveFlightReview?.proposal == nil)
            let done = String(localized: .commonDone)
            try await activateHostedButton(done, in: reopened.view) { $0 == done }
            try await waitForAsync { host.presentedViewController == nil }
        }
    }

    private static func reviewList(in view: UIView) -> UICollectionView? {
        if let list = view as? UICollectionView {
            return list
        }
        return view.subviews.lazy.compactMap { reviewList(in: $0) }.first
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
