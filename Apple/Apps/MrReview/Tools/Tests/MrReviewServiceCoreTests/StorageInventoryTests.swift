import Foundation
import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewServiceCore
import Testing

@MainActor
struct StorageInventoryTests {
    private func inventory(_ world: ReviewTestWorld) async throws -> ServerStorageInventory {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try await decoder.decode(
            ServerStorageInventory.self,
            from: world.mini.perform(.storage),
        )
    }

    @Test func onlySubmittedReportsFollowTheirPairingAcrossRestart() async throws {
        try await ReviewTestWorld.run { world in
            let phone = world.phone.session
            let mac = world.mac.session
            let preview = try await phone.measureStorage()
            let before = try await inventory(world)
            #expect(before.reports.isEmpty)
            #expect(before.otherBytes > 0)
            #expect(before.checkoutBytes != nil)
            #expect(before.previewID == nil)
            await #expect(throws: Access.stale) {
                try await world.mini.perform(.cleanup(previewID: String(repeating: "0", count: 64)))
            }

            try await phone.updateDownloads(.limit(.small), from: preview)
            try await phone.sendStorageReport(preview)
            let first = try #require(try await inventory(world).reports.first)
            #expect(first.report == preview.report)
            let updated = try await phone.measureStorage()
            #expect(updated.report.cacheLimitBytes != preview.report.cacheLimitBytes)
            try await phone.sendStorageReport(updated)
            let other = try await mac.measureStorage()
            try await mac.sendStorageReport(other)
            try await world.restartMini()
            let restored = try await inventory(world).reports
            #expect(restored.count == 2)
            #expect(restored.first { $0.id == first.id }?.report == updated.report)
            #expect(restored.first { $0.id != first.id }?.report == other.report)

            _ = try await world.mini.perform(.revoke(first.id))
            let remaining = try await inventory(world).reports
            #expect(remaining.count == 1)
            #expect(remaining.first?.id != first.id)
        }
    }

    @Test func invalidUploadsCannotReplaceTheLastReport() async throws {
        try await ReviewTestWorld.run { world in
            let phone = world.phone.session
            let preview = try await phone.measureStorage()
            try await phone.sendStorageReport(preview)
            let grant = try #require(phone.grant)
            for payload in [Data(#"{"storeBytes":-1}"#.utf8), Data(repeating: 32, count: 4097)] {
                let connection = WorldConnection(listener: world.listener, prepare: { request in
                    var changed = request
                    changed.httpBody = payload
                    return changed
                })
                let transport = PairedTransport(grant.pairing, connection: connection)
                await #expect(throws: DiscussionError.self) {
                    try await transport.sendStorageReport(preview.report)
                }
            }
            #expect(try await inventory(world).reports.map(\.report) == [preview.report])
        }
    }

    @Test func allocationExcludesSymlinksAndCountsRollbackWithinPublishing() throws {
        let manager = FileManager.default
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let installation = Installation(checkout: root.appending(path: "repo"), parent: root)
        try Installation.secureDirectory(installation.generation)
        defer { try? manager.removeItem(at: root) }
        func write(_ folder: URL) throws {
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(repeating: 42, count: 8000).write(to: folder.appending(path: "file"))
        }
        let pulls = installation.generation.appending(path: "pulls/" + UUID().uuidString)
        try write(pulls.appending(path: "reviews"))
        try write(pulls.appending(path: "objects.git"))
        try write(installation.checkout)
        try manager.createSymbolicLink(
            at: installation.home.appending(path: "outside"),
            withDestinationURL: installation.checkout,
        )
        let result = try StorageFootprint.scan(installation)
        #expect(result.reviews > 0)
        #expect(result.git > 0)
        #expect(result.other == 0)
        #expect(result.updates == nil)
        let updates = root.appending(path: "updates")
        try write(updates.appending(path: "server-backup-old"))
        try write(updates.appending(path: "releases/51/server-backup-new/data"))
        try write(updates.appending(path: "symbols"))
        let sizes = try #require(StorageFootprint.publishing(updates))
        #expect(sizes.count == 2)
        #expect(sizes.backups > 0)
        #expect(sizes.total > sizes.backups)
    }
}
