import SnapshotKitTesting
import Testing
@testable import WhereUI

@MainActor
struct CalendarTooltipSnapshotTests {
    @Test func calendarTooltips() async {
        await assertSnapshots(of: CalendarTooltipSnapshot.self)
    }
}
