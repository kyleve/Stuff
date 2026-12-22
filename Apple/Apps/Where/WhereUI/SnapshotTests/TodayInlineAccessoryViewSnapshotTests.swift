import SnapshotKitTesting
import Testing
import WhereWidgetUI

@MainActor
struct TodayInlineAccessoryViewSnapshotTests {
    @Test func todayInlineAccessory() async {
        await assertSnapshots(of: TodayInlineAccessoryView.self, captureMode: .immediateComponent)
    }
}
