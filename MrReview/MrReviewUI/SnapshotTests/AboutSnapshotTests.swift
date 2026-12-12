@testable import MrReviewUI
import SnapshotKitTesting
import Testing

@MainActor
struct AboutSnapshotTests {
    @Test func credits() async {
        await assertSnapshots(of: AboutSnapshots.self)
    }
}
