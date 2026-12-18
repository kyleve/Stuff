import MrReviewUI
import SnapshotKitTesting
import Testing

@MainActor
struct ReaderSnapshotTests {
    @Test func reader() async {
        await assertSnapshots(of: ReaderSnapshots.self)
    }
}
