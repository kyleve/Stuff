import MrReviewUI
import SnapshotKitTesting
import Testing

@MainActor
struct PairSnapshotTests {
    @Test func pairing() async {
        await assertSnapshots(of: PairSnapshots.self)
    }
}
