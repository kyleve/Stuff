import SnapshotKitTesting
import Testing
@testable import WhereUI

@MainActor
struct AlertsSettingsViewSnapshotTests {
    @Test func alerts() async {
        await assertSnapshots(of: AlertsSettingsView.self)
    }
}
