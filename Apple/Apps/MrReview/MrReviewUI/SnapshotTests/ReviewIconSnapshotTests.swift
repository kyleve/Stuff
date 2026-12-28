@testable import MrReviewUI
import SnapshotKitTesting
import Testing

@MainActor
struct ReviewIconSnapshotTests {
    @Test func icons() async {
        await assertSnapshots(of: ReviewIconSnapshots.self)
    }
}
