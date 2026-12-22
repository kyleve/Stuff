import SnapshotKitTesting
import Testing
@testable import WhereUI

@MainActor
struct CloudSyncStatusViewSnapshotTests {
    @Test func syncStatus() async {
        await assertSnapshots(of: CloudSyncStatusView.self, captureMode: .afterMeasurement)
    }
}
