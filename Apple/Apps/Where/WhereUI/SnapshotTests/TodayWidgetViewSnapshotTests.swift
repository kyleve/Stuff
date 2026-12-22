import SnapshotKitTesting
import Testing
import WhereWidgetUI

@MainActor
struct TodayWidgetViewSnapshotTests {
    @Test func todayWidget() async {
        await assertSnapshots(of: TodayWidgetView.self, captureMode: .immediateComponent)
    }
}
