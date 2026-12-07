import Foundation
import MrReviewAPI

/// Compiled alongside the app's transport sources in the process test.
/// Pass the disposable credential on stdin so it never appears in arguments.
@main
private enum LiveTransport {
    private enum Failure: Error {
        case timeout
        case pairing
        case inventory
        case asset
        case acceptedWrongPin
        case missingHint
        case staleRead
    }

    static func main() async {
        do {
            let data = FileHandle.standardInput.readDataToEndOfFile()
            let pairing = try ReviewPairing.parse(String(decoding: data, as: UTF8.self))
            guard CommandLine.arguments.count == 2 else { throw Failure.pairing }
            let draft = URL(filePath: CommandLine.arguments[1])
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask { try await verify(pairing: pairing, draft: draft) }
                group.addTask {
                    try await Task.sleep(for: .seconds(75))
                    throw Failure.timeout
                }
                defer { group.cancelAll() }
                _ = try await group.next()
            }
        } catch {
            // URLSession errors may contain addresses or request metadata.
            let reason = (error as? Failure).map { String(describing: $0) } ?? "transport"
            FileHandle.standardError.write(Data("Native client check failed (\(reason)).\n".utf8))
            exit(1)
        }
    }

    private static func verify(pairing: ReviewPairing, draft: URL) async throws {
        let client = PairedTransport(pairing)
        let inventory = try await client.changes(since: nil)
        guard inventory.reviews.count == 1, let review = inventory.reviews.first else {
            throw Failure.inventory
        }
        let content = try await client.content(reviewID: review.id, digest: review.digest)
        guard let asset = content.assets.first else { throw Failure.asset }
        let image = try await client.image(
            reviewID: review.id,
            digest: review.digest,
            assetID: asset.id,
        )
        guard image.starts(with: [137, 80, 78, 71]) else { throw Failure.asset }

        let wrong = PairedTransport(ReviewPairing(
            endpoint: pairing.endpoint,
            fingerprint: String(repeating: "0", count: 64),
            token: pairing.token,
        ))
        do {
            _ = try await wrong.changes(since: nil)
            throw Failure.acceptedWrongPin
        } catch is URLError {
            // A pin failure must stop the connection before an HTTP response.
        }

        let (events, hints) = AsyncStream<Void>.makeStream()
        let socket = Task {
            defer { hints.finish() }
            try await client.observe { hints.yield(()) }
        }
        defer { socket.cancel() }
        var iterator = events.makeAsyncIterator()
        guard await iterator.next() != nil else { throw Failure.missingHint }
        try Data("# Native transport edit\n".utf8).write(to: draft, options: .atomic)
        guard await iterator.next() != nil else { throw Failure.missingHint }
        let updates = try await client.changes(since: inventory.cursor)
        guard !updates.reset, let edited = updates.reviews.first, edited.id == review.id,
              edited.digest != review.digest else { throw Failure.inventory }
        do {
            _ = try await client.content(reviewID: review.id, digest: review.digest)
            throw Failure.staleRead
        } catch ReviewClientError.changed {}
    }
}
