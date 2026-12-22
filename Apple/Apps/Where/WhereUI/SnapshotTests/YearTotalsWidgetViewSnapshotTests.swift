import SnapshotKitTesting
import Testing
import WhereWidgetUI

@MainActor
struct YearTotalsWidgetViewSnapshotTests {
    @Test func yearTotalsWidget() async {
        await assertSnapshots(of: YearTotalsWidgetView.self, captureMode: .immediateComponent)
    }
}
