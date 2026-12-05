import SwiftUI
import TestHostSupport
import Testing
import WhereCore
@testable import WhereUI

@MainActor
@Suite(.serialized)
struct CalendarZoomOverlayTests {
    private let month = CalendarPresentationState.Target.month(CalendarDay(
        year: 2026,
        month: 11,
        day: 1,
    ))
    private let viewport = CGRect(x: 0, y: 0, width: 402, height: 800)

    private func preparingZoom() -> CalendarZoomTransitionState {
        let zoom = CalendarZoomTransitionState()
        zoom.begin(
            from: .init(
                mode: .overview,
                frames: [month: CGRect(x: 100, y: 0, width: 120, height: 100)],
                viewport: viewport,
                content: viewport,
            ),
            to: .detail,
            focus: month,
        )
        return zoom
    }

    @Test func missingDestinationMeasurementReleasesTheCalendar() async throws {
        let zoom = preparingZoom()
        let phase = try #require(zoom.phase)
        let overlay = CalendarZoomOverlay(phase: phase) { _, _ in
            Color.blue
        } completion: { id in
            _ = zoom.finish(id)
        }
        try await show(UIHostingController(rootView: overlay)) { _ in
            // No incoming anchors arrive, so the animation cannot start or call its completion.
            try await waitForAsync { zoom.phase == nil }
        }
    }

    @Test(arguments: [false, true])
    func mountsEachEndpointOnce(destinationAlreadyReady: Bool) async throws {
        let zoom = preparingZoom()
        let source = try #require(zoom.phase)
        var mounts: [CalendarPresentationState.Mode: Int] = [:]
        var finished: CalendarZoomTransitionState.ID?

        var overlay = CalendarZoomFlightFixture(
            phase: nil,
            mounted: { mounts[$0, default: 0] += 1 },
            finished: { finished = $0 },
        )

        func measuredDestination() throws -> CalendarZoomTransitionState.Phase {
            zoom.updateMeasurement(.init(
                mode: .detail,
                frames: [month: CGRect(x: 16, y: 0, width: 370, height: 360)],
                viewport: viewport,
                content: viewport,
            ))
            return try #require(zoom.phase)
        }

        let initialPhase = try destinationAlreadyReady ? measuredDestination() : source
        let host = UIHostingController(rootView: overlay)
        try await show(host) { host in
            host.view.window?.layer.speed = 1
            overlay.phase = initialPhase
            host.rootView = overlay
            if !destinationAlreadyReady {
                try await waitForAsync { mounts[.overview] == 1 }
                overlay.phase = try measuredDestination()
                host.rootView = overlay
            }
            try await waitForAsync { finished == source.source.id }
            #expect(mounts == [.overview: 1, .detail: 1])
        }
    }
}

/// Exercise the flight directly so the overlay's recovery cannot satisfy the completion check.
private struct CalendarZoomFlightFixture: View {
    var phase: CalendarZoomTransitionState.Phase?
    let mounted: (CalendarPresentationState.Mode) -> Void
    let finished: (CalendarZoomTransitionState.ID) -> Void

    var body: some View {
        if let phase {
            CalendarZoomFlight(phase: phase) { _, mode in
                Color.blue.onAppear { mounted(mode) }
            } completion: { finished($0) }
                .transaction { $0.animation = nil }
        }
    }
}
