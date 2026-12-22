import SnapshotKitTesting
import Testing
@testable import WhereUI

@MainActor
struct EvidenceListViewSnapshotTests {
    @Test func attachments() async {
        await assertSnapshots(of: EvidenceListView.self, captureMode: .afterMeasurement)
    }
}
