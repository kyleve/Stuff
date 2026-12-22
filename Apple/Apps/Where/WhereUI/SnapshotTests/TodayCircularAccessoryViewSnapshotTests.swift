import SnapshotKitTesting
import Testing
import WhereWidgetUI

@MainActor
struct TodayCircularAccessoryViewSnapshotTests {
    @Test func todayCircularAccessory() async {
        await assertSnapshots(of: TodayCircularAccessoryView.self, captureMode: .immediateComponent)
    }
}
