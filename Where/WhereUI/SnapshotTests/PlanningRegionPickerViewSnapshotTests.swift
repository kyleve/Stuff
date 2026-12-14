import SnapshotKitTesting
import Testing
@testable import WhereUI

@MainActor
struct PlanningRegionPickerViewSnapshotTests {
    @Test func planningRegionPicker() async {
        await PreviewSupport.loadPickerArtwork()
        await assertSnapshots(of: PlanningRegionPickerView.self, captureMode: .afterMeasurement)
    }
}
