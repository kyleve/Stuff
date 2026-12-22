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

    private func begin(_ zoom: CalendarZoomTransitionState) {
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
    }

    @Test(arguments: [false, true])
    func modeChangeCrossfadesOnlyWhenTilesCannotMove(hasDestination: Bool) async throws {
        let zoom = CalendarZoomTransitionState()
        var faded = false
        var moved = false
        var restored: [CalendarPresentationState.Target] = []
        let overlay = CalendarZoomOverlayFixture(zoom: zoom, mounted: { _ in }) { id in
            moved = zoom.finish(id) { restored.append($0) }
        }
        try await show(UIHostingController(rootView: overlay)) { host in
            host.view.window?.layer.speed = 1
            zoom.withModeChange(style: .init(), finish: { id in
                // Once the crossfade starts, late geometry must not start a second animation.
                zoom.updateMeasurement(destination)
                #expect(zoom.phase?.showsTiles == false)
                #expect(zoom.takeReadyFocus() == nil)
                faded = zoom.finish(id) { restored.append($0) }
            }) {
                begin(zoom)
                zoom.requestFocusAfterLayout(month)
                if hasDestination {
                    zoom.updateMeasurement(destination)
                    #expect(zoom.takeReadyFocus() == nil)
                }
            }
            try await waitForAsync { zoom.phase == nil }
            #expect(faded == !hasDestination)
            #expect(moved == hasDestination)
            #expect(restored == [month])
            #expect(zoom.takeReadyFocus() == nil)
        }
    }

    private var destination: CalendarZoomTransitionState.Measurement {
        .init(
            mode: .detail,
            frames: [month: CGRect(x: 16, y: 0, width: 370, height: 360)],
            viewport: viewport,
            content: viewport,
        )
    }

    @Test(arguments: [false, true])
    func mountsEachEndpointOnce(destinationAlreadyReady: Bool) async throws {
        let zoom = CalendarZoomTransitionState()
        var mounts: [CalendarPresentationState.Mode: Int] = [:]
        var finished: CalendarZoomTransitionState.ID?

        let overlay = CalendarZoomOverlayFixture(
            zoom: zoom,
            mounted: { mounts[$0, default: 0] += 1 },
            finished: { finished = $0 },
        )

        let host = UIHostingController(rootView: overlay)
        try await show(host) { host in
            host.view.window?.layer.speed = 1
            begin(zoom)
            let id = try #require(zoom.phase?.source.id)
            if !destinationAlreadyReady {
                try await waitForAsync { mounts[.overview] == 1 }
            }
            zoom.updateMeasurement(destination)
            try await waitForAsync { finished == id }
            #expect(mounts == [.overview: 1, .detail: 1])
        }
    }
}

private struct CalendarZoomOverlayFixture: View {
    let zoom: CalendarZoomTransitionState
    let mounted: (CalendarPresentationState.Mode) -> Void
    let finished: (CalendarZoomTransitionState.ID) -> Void

    var body: some View {
        if let phase = zoom.phase {
            CalendarZoomOverlay(phase: phase) { _, mode in
                Color.blue.onAppear { mounted(mode) }
            } completion: { finished($0) }
        }
    }
}
