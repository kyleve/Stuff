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

    private struct Offer: Decodable {
        let address: String
        let code: String
    }

    static func main() async {
        do {
            let data = FileHandle.standardInput.readDataToEndOfFile()
            let offer = try JSONDecoder().decode(Offer.self, from: data)
            let server = try ReviewServer(address: offer.address)
            let request = ReviewPairRequest(code: offer.code, deviceName: "Native transport")
            let wrong = try ReviewServer(
                endpoint: server.endpoint,
                fingerprint: String(repeating: "0", count: 64),
            )
            do {
                _ = try await PairedTransport.redeem(server: wrong, request: request)
                throw Failure.acceptedWrongPin
            } catch is URLError {
                // The failed handshake must leave the one-use code available.
            }
            let pairing = try await PairedTransport.redeem(server: server, request: request)
            guard CommandLine.arguments.count == 2 else { throw Failure.pairing }
            if let url = URL(string: CommandLine.arguments[1]),
               let destination = ReviewDestination(url: url)
            {
                try await openIntactLink(destination, pairing: pairing)
                return
            }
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

    /// Start a separate client process with no cached timeline. A damaged
    /// later capture must not strand a previously shared, intact destination.
    private static func openIntactLink(
        _ link: ReviewDestination,
        pairing: ReviewPairing,
    ) async throws {
        let client = PairedTransport(pairing)
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await client.pull(.sources)
        }
        do {
            _ = try await cancelled.value
            throw Failure.inventory
        } catch is CancellationError {}
        let sources = try await client.pull(.sources)
        guard try await client.pull(.sources) == sources else { throw Failure.inventory }
        let inventory = try await client.changes(since: nil)
        guard let review = inventory.reviews.first(where: { $0.id == link.reviewID }),
              review.historyIssue != nil,
              let digest = review.historyDigest else { throw Failure.inventory }
        let history = try await client.history(reviewID: review.id, digest: digest)
        guard history.count == 1, let entry = history.first,
              entry.id == link.revision else { throw Failure.inventory }
        let content = try await client.content(
            reviewID: review.id,
            digest: entry.digest,
            revision: entry.id,
        )
        guard content.pages.contains(where: { $0.id == link.pageID }),
              let image = content.assets.first
        else {
            throw Failure.staleRead
        }
        let bytes = try await client.image(
            reviewID: review.id,
            digest: entry.digest,
            assetID: image.id,
            revision: entry.id,
        )
        guard bytes.starts(with: [137, 80, 78, 71]) else { throw Failure.asset }
    }

    private static func verify(pairing: ReviewPairing, draft: URL) async throws {
        let client = PairedTransport(pairing)
        let inventory = try await client.changes(since: nil)
        guard inventory.reviews.count == 2, let review = inventory.reviews.first else {
            throw Failure.inventory
        }
        let answers = try await client.answers(reviewID: review.id, retry: nil)
        let preview = try await client.previewBatch(reviewID: review.id, requestIDs: [])
        let clearance = try await client.clearance(reviewID: review.id)
        guard !answers.available, answers.jobs.isEmpty, preview.requestIDs.isEmpty,
              clearance.signOff.status == "unknown", clearance.completion.status == "unknown"
        else { throw Failure.inventory }
        let version = ReviewDraft(
            draftID: UUID().uuidString.lowercased(),
            versionID: UUID().uuidString.lowercased(),
            parentVersionID: nil,
            payload: Data("private".utf8),
        )
        let shared = try await client.drafts(reviewID: review.id, change: .save(version))
        let fetched = try await client.drafts(reviewID: review.id, change: nil)
        let remaining = try await client.drafts(
            reviewID: review.id,
            change: .remove(draftID: version.draftID, versionID: version.versionID),
        )
        guard shared == [version], fetched == shared,
              remaining.isEmpty else { throw Failure.inventory }
        let discussion = try await client.discussion(reviewID: review.id, revision: nil)
        guard discussion.threads.isEmpty, discussion.digest == review.discussionDigest else {
            throw Failure.inventory
        }
        let content = try await client.content(
            reviewID: review.id,
            digest: review.digest,
            revision: nil,
        )
        guard let asset = content.assets.first else { throw Failure.asset }
        let image = try await client.image(
            reviewID: review.id,
            digest: review.digest,
            assetID: asset.id,
            revision: nil,
        )
        guard image.starts(with: [137, 80, 78, 71]) else { throw Failure.asset }

        guard let digest = review.historyDigest else { throw Failure.inventory }
        let history = try await client.history(reviewID: review.id, digest: digest)
        guard let first = history.first else { throw Failure.inventory }

        let wrong = try PairedTransport(ReviewPairing(
            server: ReviewServer(
                endpoint: pairing.endpoint,
                fingerprint: String(repeating: "0", count: 64),
            ),
            token: pairing.token,
            generation: pairing.generation,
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
            _ = try await client.content(reviewID: review.id, digest: review.digest, revision: nil)
            throw Failure.staleRead
        } catch ReviewClientError.changed {}
        let pinned = try await client.content(
            reviewID: review.id,
            digest: first.digest,
            revision: first.id,
        )
        guard pinned == content else { throw Failure.staleRead }
        let saved = try await client.image(
            reviewID: review.id,
            digest: first.digest,
            assetID: asset.id,
            revision: first.id,
        )
        guard saved.starts(with: [137, 80, 78, 71]) else { throw Failure.asset }
    }
}
