import SnapshotKitTesting
import Testing
@testable import WhereUI

@MainActor
struct VisibleYearSettingsViewSnapshotTests {
    @Test func reportYear() async {
        await assertSnapshots(of: VisibleYearSettingsView.self, captureMode: .afterMeasurement)
    }
}
