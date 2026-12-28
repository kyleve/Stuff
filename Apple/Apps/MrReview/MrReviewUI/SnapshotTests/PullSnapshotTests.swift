import MrReviewUI
import SnapshotKitTesting
import Testing

@MainActor
struct PullSnapshotTests {
    @Test func pull() async {
        await assertSnapshots(of: PullSnapshots.self)
    }
}
