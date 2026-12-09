import MrReviewUI
import SnapshotKitTesting
import Testing

@MainActor
struct RevisionSnapshotTests {
    @Test func revisions() async {
        await assertSnapshots(of: RevisionSnapshots.self)
    }
}
