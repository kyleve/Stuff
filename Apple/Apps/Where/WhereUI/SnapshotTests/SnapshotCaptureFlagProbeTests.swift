@_spi(Testing) import SnapshotKitTesting
import SwiftUI
import TestHostSupport
import Testing
import UIKit
@testable import WhereUI

/// The pipeline writes the capture trait in SnapshotKitTesting. A WhereUI view
/// must read the same key after UIKit bridges it into SwiftUI. A broken bridge
/// or duplicate type identity silently returns the default and turns the probe red.
@MainActor
struct SnapshotCaptureFlagProbeTests {
    @Test func whereUIViewsReadTheCaptureFlagDuringCapture() async throws {
        try waitFor { hostKeyWindow() != nil }
        let host = UIHostingController(
            rootView: SnapshotCaptureFlagProbe().frame(width: 100, height: 100),
        )
        host.view.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        let image = try await renderSnapshotImage(
            of: host,
            named: "whereui-capture-flag-probe",
            safeAreaInsets: .zero,
        )
        let center = image.probePixel(atUnitPoint: CGPoint(x: 0.5, y: 0.5))
        #expect(center.green > 0.5)
        #expect(center.red < 0.5)
    }
}
