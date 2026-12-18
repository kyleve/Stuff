@testable import MrReviewUI
import SnapshotKitTesting
import Testing

@MainActor
struct RecordingSnapshotTests {
    @Test func playback() async {
        await assertSnapshots(of: RecordingSnapshots.self)
    }
}
