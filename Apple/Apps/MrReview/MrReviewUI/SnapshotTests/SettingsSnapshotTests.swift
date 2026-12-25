import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewUI
import SnapshotKit
import SnapshotKitTesting
import SwiftData
import SwiftUI
import Testing

@MainActor
struct SettingsSnapshotTests {
    @Test func storage() async {
        await assertSnapshots(of: StorageSnapshots.self)
    }

    @Test func settings() async {
        await assertSnapshots(of: SettingsSnapshots.self)
    }

    /// The detail pages need a restored session. Keep the in-memory vault and
    /// store here so previews never open the installed app's private library.
    @Test func details() async throws {
        for page in [SettingsPage.connection, .notifications, .savedText, .recovery] {
            let schema = Schema(ReviewStorage.modelTypes)
            let container = try ModelContainer(for: schema, configurations: [
                ModelConfiguration(schema: schema, isStoredInMemoryOnly: true),
            ])
            let session = ReviewSession(
                store: DeviceStore(modelContainer: container),
                vault: ExampleVault(),
                redeem: { _, _ in throw CancellationError() },
                connect: { PairedTransport($0) },
            )
            try await session.restore()
            session.pullRegistrations = nil
            session.recoveredText = [UUID(): "Check the permission request."]
            let screen = NavigationStack {
                SettingsDestinationView(
                    route: .page(page),
                    session: session,
                    inspect: {},
                    forget: { Issue.record("Unexpected disconnect") },
                )
            }.font(.body).reviewRoot()
            await assertSnapshots(
                of: screen,
                named: String(describing: page),
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    layoutTraits: [.phonePortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            )
        }
    }
}

private struct ExampleVault: PairingVault {
    func load() throws -> ReviewPairing? {
        try ReviewPairing(
            server: ReviewServer(address: "mini.example.ts.net"),
            token: String(repeating: "b", count: 64),
            generation: .init(service: UUID(), device: UUID()),
        )
    }

    func replace(with _: ReviewPairing?) throws {
        throw CancellationError()
    }
}
