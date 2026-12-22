import SnapshotKitTesting
import Testing
import WhereWidgetUI

@MainActor
struct YearTotalsRectangularAccessoryViewSnapshotTests {
    @Test func yearTotalsRectangularAccessory() async {
        await assertSnapshots(
            of: YearTotalsRectangularAccessoryView.self,
            captureMode: .immediateComponent,
        )
    }
}
