import SnapshotKit
import SwiftUI
import TestHostSupport
import Testing
@_spi(Testing) @testable import WhereUI

@MainActor
struct AdaptivePaneContainerTests {
    @Test func oneMountedContainerRespondsToBoundsTraitsAndReservedRegions() async throws {
        let state = AdaptivePaneHostState()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            AdaptivePaneContainer { arrangement in
                Color.clear.onChange(of: arrangement, initial: true) { _, value in
                    state.arrangement = value
                }
            }
        })
        host.safeAreaRegions = []
        try await show(host) { controller in
            for _ in 0 ..< 2 {
                for pose in [
                    SnapshotConfiguration.DuoPose.outerPortrait,
                    .innerPortrait,
                    .tabletop,
                    .book,
                    .narrow,
                    .outerPortrait,
                ] {
                    try await AdaptivePaneTestSupport.resize(controller, state: state, to: pose)
                    let expected: AdaptivePaneArrangement = switch pose {
                        case .outerPortrait, .outerLandscape, .narrow: .compact
                        case .innerPortrait, .innerLandscape: .columns(
                                browseWidth: AdaptivePaneTestSupport.multiplePaneStyle
                                    .minimumControlsWidth,
                                spacing: 0,
                            )
                        case .tabletop: .columns(browseWidth: pose.size.width / 2, spacing: 0)
                        case .book: .columns(browseWidth: 455.5, spacing: 40)
                    }
                    try await waitForAsync {
                        state.arrangement == expected
                    }
                }
            }
        }
    }
}
