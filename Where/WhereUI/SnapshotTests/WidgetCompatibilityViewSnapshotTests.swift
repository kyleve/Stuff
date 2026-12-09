import SnapshotKitTesting
import Testing
import WhereWidgetUI

@MainActor
struct WidgetCompatibilityViewSnapshotTests {
    @Test func widgetCompatibility() async {
        await assertSnapshots(of: WidgetCompatibilityView.self)
    }
}
