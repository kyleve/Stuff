import SnapshotKitTesting
import Testing
@testable import WhereUI

@MainActor
struct CalendarAttachmentsViewSnapshotTests {
    @Test func savedItemsForOneDay() async {
        await assertSnapshots(of: CalendarAttachmentsView.self)
    }
}
