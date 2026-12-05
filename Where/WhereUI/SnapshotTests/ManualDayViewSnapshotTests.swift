import SnapshotKitTesting
import Testing
@testable import WhereUI

@MainActor
struct ManualDayViewSnapshotTests {
    @Test func manualDay() async {
        await PreviewSupport.loadPickerArtwork()
        await assertSnapshots(of: ManualDayView.self, captureMode: .afterMeasurement)
    }
}
