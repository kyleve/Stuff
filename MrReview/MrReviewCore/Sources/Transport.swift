import CryptoKit
import Foundation
import MrReviewAPI
import Security

protocol ReviewTransport: Sendable {
    func changes(since cursor: String?) async throws -> ReviewChanges
    func content(reviewID: String, digest: String, revision: String?) async throws -> ReviewContent
    func image(reviewID: String, digest: String, assetID: String, revision: String?) async throws
        -> Data
    func history(reviewID: String, digest: String) async throws -> [ReviewRevision]
    func discussion(reviewID: String, revision: String?) async throws -> ReviewDiscussion
    func evidence(reviewID: String, digest: String) async throws -> Data
    func send(reviewID: String, mutation: DiscussionMutation) async throws -> DiscussionReceipt
    func drafts(reviewID: String, change: ReviewDraftChange?) async throws -> [ReviewDraft]
    func answers(reviewID: String, retry: ImmediateRetry?) async throws -> ImmediateAnswers
    func previewBatch(reviewID: String, requestIDs: [String]) async throws -> ReviewBatch
    func clearance(reviewID: String) async throws -> ReviewClearance
    func observe(_ changed: @escaping @Sendable () async -> Void) async throws
}

private final class CertificatePin: NSObject, URLSessionTaskDelegate {
    let digest: String
    init(_ digest: String) {
        self.digest = digest
    }

    func urlSession(
        _: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping @Sendable (
            URLSession.AuthChallengeDisposition,
            URLCredential?
        ) -> Void,
    ) {
        guard challenge.protectionSpace
            .authenticationMethod == NSURLAuthenticationMethodServerTrust,
            let trust = challenge.protectionSpace.serverTrust,
            let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
            let leaf = chain.first,
            SHA256.hash(data: SecCertificateCopyData(leaf) as Data).hex == digest,
            SecTrustSetAnchorCertificates(trust, [leaf] as CFArray) == errSecSuccess,
            SecTrustSetAnchorCertificatesOnly(trust, true) == errSecSuccess,
            SecTrustEvaluateWithError(trust, nil)
        else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }
        // Use the paired leaf as this connection’s only anchor while keeping
        // hostname, validity and server-auth checks. Never install system trust.
        completionHandler(.useCredential, URLCredential(trust: trust))
    }

    /// Streaming URLSession requests can bypass the session-level challenge
    /// callback. Pin both per-task REST challenges and the WebSocket handshake.
    func urlSession(
        _ session: URLSession,
        task _: URLSessionTask,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping @Sendable (
            URLSession.AuthChallengeDisposition,
            URLCredential?
        ) -> Void,
    ) {
        urlSession(session, didReceive: challenge, completionHandler: completionHandler)
    }

    func urlSession(
        _: URLSession,
        task _: URLSessionTask,
        willPerformHTTPRedirection _: HTTPURLResponse,
        newRequest _: URLRequest,
    ) async -> URLRequest? {
        nil
    }
}

final class PairedTransport: ReviewTransport {
    private let pairing: ReviewPairing
    private let session: URLSession

    init(_ pairing: ReviewPairing) {
        self.pairing = pairing
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.timeoutIntervalForRequest = 15
        session = URLSession(
            configuration: configuration,
            delegate: CertificatePin(pairing.fingerprint),
            delegateQueue: nil,
        )
    }

    deinit { session.invalidateAndCancel() }

    private func request(
        _ path: [String],
        query: [URLQueryItem],
        socket: Bool,
    ) throws -> URLRequest {
        guard path.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." && !$0.contains("/") }),
              var url = URLComponents(url: pairing.endpoint, resolvingAgainstBaseURL: false)
        else { throw ReviewClientError.invalidResponse }
        url.scheme = socket ? "wss" : "https"
        url.path = "/api/" + path.joined(separator: "/")
        url.queryItems = query.isEmpty ? nil : query
        guard let endpoint = url.url else { throw ReviewClientError.invalidResponse }
        var request = URLRequest(url: endpoint)
        request.setValue("Bearer " + pairing.token, forHTTPHeaderField: "Authorization")
        request.setValue(ReviewBuild.id, forHTTPHeaderField: "X-Mr-Review-Build")
        return request
    }

    private func exchange(
        _ path: [String],
        query: [URLQueryItem] = [],
        body: Data? = nil,
    ) async throws -> (data: Data, next: String?) {
        var outgoing = try request(path, query: query, socket: false)
        if let body {
            outgoing.httpMethod = "POST"
            outgoing.setValue("application/json", forHTTPHeaderField: "Content-Type")
            outgoing.httpBody = body
        }
        let (bytes, response) = try await session.bytes(
            for: outgoing,
            delegate: CertificatePin(pairing.fingerprint),
        )
        guard let http = response as? HTTPURLResponse
        else { throw ReviewClientError.invalidResponse }
        switch http.statusCode {
            case 401, 403: throw ReviewClientError.rejected
            case 404: throw ReviewClientError.unavailable
            case 409 where body == nil: throw ReviewClientError.changed
            case 400, 409, 413, 422:
                guard body != nil else { throw ReviewClientError.server(http.statusCode) }
            case 200, 426: break
            default: throw ReviewClientError.server(http.statusCode)
        }
        let limit = 32 * 1024 * 1024
        guard response.expectedContentLength <= limit
        else { throw ReviewClientError.invalidResponse }
        var data = Data()
        data.reserveCapacity(max(0, Int(response.expectedContentLength)))
        for try await byte in bytes {
            guard data.count < limit else { throw ReviewClientError.invalidResponse }
            data.append(byte)
        }
        if http.statusCode == 426 {
            let failure = try JSONDecoder().decode(ReviewFailure.self, from: data)
            throw ReviewClientError.differentBuild(failure.build)
        }
        if http.statusCode != 200 {
            let failure = try? JSONDecoder().decode(ReviewFailure.self, from: data)
            throw DiscussionError
                .conflict(failure?
                    .message ??
                    "The Mac declined this change. Refresh and check the original before trying again.")
        }
        return (data, http.value(forHTTPHeaderField: "X-Mr-Review-Next"))
    }

    func discussion(reviewID: String, revision: String?) async throws -> ReviewDiscussion {
        let query = revision.map { [URLQueryItem(name: "revision", value: $0)] } ?? []
        let result = try await exchange(["reviews", reviewID, "discussion"], query: query)
        return try JSONDecoder().decode(ReviewDiscussion.self, from: result.data)
    }

    func evidence(reviewID: String, digest: String) async throws -> Data {
        try await exchange(["reviews", reviewID, "discussion", "evidence", digest]).data
    }

    func send(reviewID: String, mutation: DiscussionMutation) async throws -> DiscussionReceipt {
        let result = try await exchange(
            ["reviews", reviewID, "discussion"],
            body: JSONEncoder().encode(mutation),
        )
        return try JSONDecoder().decode(DiscussionReceipt.self, from: result.data)
    }

    func drafts(reviewID: String, change: ReviewDraftChange?) async throws -> [ReviewDraft] {
        let result = try await exchange(
            ["reviews", reviewID, "drafts"],
            body: change.map { try JSONEncoder().encode($0) },
        )
        return try JSONDecoder().decode([ReviewDraft].self, from: result.data)
    }

    func history(reviewID: String, digest: String) async throws -> [ReviewRevision] {
        var revisions: [ReviewRevision] = []
        var seen = Set<String>()
        var after: String?
        var bytes = 0
        repeat {
            var query = [URLQueryItem(name: "digest", value: digest)]
            if let after {
                query.append(.init(name: "after", value: after))
            }
            let page = try await exchange(["reviews", reviewID, "history"], query: query)
            bytes += page.data.count
            guard bytes <= 128 * 1024 * 1024 else { throw ReviewClientError.invalidResponse }
            let values = try JSONDecoder().decode([ReviewRevision].self, from: page.data)
            for value in values {
                guard seen.insert(value.id).inserted
                else { throw ReviewClientError.invalidResponse }
                revisions.append(value)
            }
            after = page.next
            if let after, after != values.last?.id {
                throw ReviewClientError.invalidResponse
            }
        } while after != nil
        return revisions
    }

    private func selector(_ digest: String, _ revision: String?) -> [URLQueryItem] {
        var items = [URLQueryItem(name: "digest", value: digest)]
        if let revision {
            items.append(.init(name: "revision", value: revision))
        }
        return items
    }

    func changes(since cursor: String?) async throws -> ReviewChanges {
        let query = cursor.map { [URLQueryItem(name: "since", value: $0)] } ?? []
        return try await JSONDecoder().decode(
            ReviewChanges.self,
            from: exchange(["sync"], query: query).data,
        )
    }

    func content(
        reviewID: String,
        digest: String,
        revision: String?,
    ) async throws -> ReviewContent {
        let data = try await exchange(
            ["reviews", reviewID],
            query: selector(digest, revision),
        ).data
        let content = try JSONDecoder().decode(ReviewContent.self, from: data)
        guard content.digest == digest else { throw ReviewClientError.changed }
        return content
    }

    func image(
        reviewID: String,
        digest: String,
        assetID: String,
        revision: String?,
    ) async throws -> Data {
        try await exchange(
            ["reviews", reviewID, "assets", assetID],
            query: selector(digest, revision),
        ).data
    }

    func answers(reviewID: String, retry: ImmediateRetry?) async throws -> ImmediateAnswers {
        let result = try await exchange(
            ["reviews", reviewID, "answers"],
            body: retry.map { try JSONEncoder().encode($0) },
        )
        return try JSONDecoder().decode(ImmediateAnswers.self, from: result.data)
    }

    func previewBatch(reviewID: String, requestIDs: [String]) async throws -> ReviewBatch {
        let result = try await exchange(
            ["reviews", reviewID, "batch"],
            body: JSONEncoder().encode(requestIDs),
        )
        return try JSONDecoder().decode(ReviewBatch.self, from: result.data)
    }

    func clearance(reviewID: String) async throws -> ReviewClearance {
        let result = try await exchange(["reviews", reviewID, "clearance"])
        return try JSONDecoder().decode(ReviewClearance.self, from: result.data)
    }

    func observe(_ changed: @escaping @Sendable () async -> Void) async throws {
        let socket = try session.webSocketTask(with: request(["events"], query: [], socket: true))
        socket.maximumMessageSize = 1024
        socket.resume()
        defer { socket.cancel(with: .goingAway, reason: nil) }
        try await withTaskCancellationHandler {
            // The host emits its first hint after registering the subscription.
            // A transport ping can finish earlier and miss a change in that gap.
            while !Task.isCancelled {
                _ = try await socket.receive()
                await changed()
            }
        } onCancel: {
            socket.cancel(with: .goingAway, reason: nil)
        }
    }
}
