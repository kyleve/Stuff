import SnapshotKitTesting
import Testing
@testable import WhereUI

@MainActor
struct DayRelabelViewSnapshotTests {
    @Test func dayRelabel() async {
        await PreviewSupport.loadPickerArtwork()
        await assertSnapshots(of: DayRelabelView.self, captureMode: .afterMeasurement)
    }
}
