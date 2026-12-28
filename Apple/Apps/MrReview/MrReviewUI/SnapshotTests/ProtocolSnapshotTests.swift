@testable import MrReviewUI
import SnapshotKitTesting
import Testing

@MainActor
struct ProtocolSnapshotTests {
    @Test func playback() async {
        await assertSnapshots(of: ProtocolSnapshots.self)
    }
}
