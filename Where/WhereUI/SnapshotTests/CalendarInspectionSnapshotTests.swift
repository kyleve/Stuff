import SnapshotKitTesting
import Testing
@testable import WhereUI

@MainActor
struct CalendarInspectionSnapshotTests {
    @Test func inspectCalendar() async {
        await assertSnapshots(of: CalendarInspectionSnapshot.self)
    }
}
