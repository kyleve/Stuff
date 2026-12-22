import SnapshotKitTesting
import Testing
@testable import WhereUI

@MainActor
struct RegionPickerViewSnapshotTests {
    @Test func picker() async {
        await PreviewSupport.loadPickerArtwork()
        await assertSnapshots(of: RegionPickerView.self, captureMode: .afterMeasurement)
    }
}
