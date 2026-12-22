import SnapshotKitTesting
import Testing
@testable import WhereUI

@MainActor
struct DataResolutionSettingsViewSnapshotTests {
    @Test func dataResolution() async {
        await assertSnapshots(of: DataResolutionSettingsView.self)
    }
}
