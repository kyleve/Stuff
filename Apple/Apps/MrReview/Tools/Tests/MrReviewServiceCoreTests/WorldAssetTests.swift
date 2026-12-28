import Foundation
import MrReviewAPI
@testable import MrReviewCore
import Synchronization
import Testing

@MainActor
struct ReviewTestWorldTestsAssets {
    @Test func truncatedFigureCannotPoisonAConditionalRead() async throws {
        try await ReviewTestWorld.run { world in
            let folder = world.repository.checkout.appending(path: "Plans/" + Fixture.series)
            let figure = try #require(Data(
                base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAAAAAA6fptVAAAACklEQVR4nGNgAAAAAgABSK+kcQAAAABJRU5ErkJggg==",
            ))
            try figure.write(to: folder.appending(path: "diagram.png"))
            try Data("# Review\n\n![Figure](diagram.png)\n".utf8)
                .write(to: folder.appending(path: "README.md"))
            let grant = try #require(world.phone.session.grant)
            let scan = try await grant.transport.changes(since: nil)
            let summary = try #require(scan.reviews.first)
            let content = try await grant.transport.content(
                reviewID: summary.id,
                digest: summary.digest,
                revision: nil,
            )
            let asset = try #require(content.assets.first)
            let statuses = Mutex<[Int]>([])
            let connection = WorldConnection(
                listener: world.listener,
                deliver: { _, response, bytes in
                    let first = statuses.withLock {
                        $0.append(response.statusCode)
                        return $0.count == 1
                    }
                    return (response, first ? Data(bytes.dropLast()) : bytes)
                },
            )
            let client = PairedTransport(grant.pairing, connection: connection)
            func load() async throws -> Data {
                try await client.image(
                    reviewID: summary.id,
                    digest: content.digest,
                    assetID: asset.id,
                    revision: nil,
                )
            }
            await #expect(throws: ReviewClientError.invalidResponse) { try await load() }
            #expect(try await load() == figure)
            #expect(try await load() == figure)
            #expect(statuses.withLock { $0 } == [200, 200, 304])
        }
    }
}
