@testable import SnapshotKit
import SwiftUI
import Testing

private struct SampleComponent: SnapshotProviding {
    static var snapshots: [SnapshotCase] {
        SnapshotCase(name: "Compact", configurations: .componentRepresentative) {
            Color.blue
        }
        SnapshotCase(name: "VoiceOver", configurations: [.init(snapshotType: .accessibility)]) {
            Color.red
        }
        SnapshotCase(name: "Expanded", configurations: [SnapshotConfiguration()]) {
            Color.green
        }
    }
}

@MainActor
struct SnapshotProvidingTests {
    @Test func builderCollectsEveryCase() {
        let names = SampleComponent.snapshots.map(\.name)
        #expect(names == ["Compact", "VoiceOver", "Expanded"])
    }

    @Test func interactiveCasesOmitAnnotationOnlySections() {
        #expect(SampleComponent.previewCases.map(\.name) == ["Compact", "Expanded"])
    }

    @Test func casesCarryTheirConfigurations() {
        let cases = SampleComponent.snapshots
        #expect(cases[0].configurations.count == [SnapshotConfiguration].componentRepresentative
            .count)
        #expect(cases[2].configurations == [SnapshotConfiguration()])
    }
}
