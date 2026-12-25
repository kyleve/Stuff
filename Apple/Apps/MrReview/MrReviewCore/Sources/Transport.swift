import CryptoKit
import Foundation
import MrReviewAPI
import Security
import Synchronization

protocol ReviewTransport: Sendable {
    func sendStorageReport(_ report: ClientStorageReport) async throws
    func recoverGeneration() async throws -> ReviewGeneration
    func versions() async throws -> ReviewVersions?
    func indexedChanges(since cursor: String?) async throws -> ReviewChanges
    func pull(_ query: PullQuery) async throws -> Data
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

extension ReviewTransport {
    func sendStorageReport(_: ClientStorageReport) async throws {
        throw ReviewClientError.unavailable
    }

    func recoverGeneration() async throws -> ReviewGeneration {
        throw ReviewClientError
            .invalidResponse
    }

    func versions() async throws -> ReviewVersions? {
        nil
    }

    func indexedChanges(since cursor: String?) async throws -> ReviewChanges {
        try await changes(since: cursor)
    }
}

private final class ServiceTrust: NSObject, URLSessionDataDelegate {
    private let transfers = Mutex<[Int: Transfer]>([:])
    let digest: String?
    init(_ digest: String?) {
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
            let trust = challenge.protectionSpace.serverTrust
        else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }
        guard let digest else {
            // Serve renews its leaf. Let the system check the chain and exact
            // hostname of the validated tailnet address on each connection.
            completionHandler(.performDefaultHandling, nil)
            return
        }
        guard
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

    private struct Transfer {
        let limit: Int
        let continuation: CheckedContinuation<(HTTPURLResponse, Data), any Error>
        var bytes = Data()
    }

    /// Register before resume. Completion removes the continuation even on
    /// cancellation. A serial session delegate delivers decompressed chunks.
    func receive(_ task: URLSessionDataTask, limit: Int) async throws -> (HTTPURLResponse, Data) {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let registered = transfers.withLock { entries in
                    guard !Task.isCancelled else { return false }
                    entries[task.taskIdentifier] = Transfer(
                        limit: limit,
                        continuation: continuation,
                    )
                    return true
                }
                if registered {
                    task.resume()
                } else {
                    continuation.resume(throwing: CancellationError())
                }
            }
        } onCancel: {
            // Cancellation can precede registration or race the delegate.
            // Always release the suspended task. Only the owner of the
            // removed transfer may resume a registered continuation.
            let transfer = self.transfers.withLock { $0.removeValue(forKey: task.taskIdentifier) }
            task.cancel()
            transfer?.continuation.resume(throwing: CancellationError())
        }
    }

    func urlSession(_: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        let overflow = transfers.withLock { entries -> Transfer? in
            let key = dataTask.taskIdentifier
            guard let limit = entries[key]?.limit else { return nil }
            guard data.count <= limit - entries[key]!.bytes.count else {
                return entries.removeValue(forKey: key)
            }
            entries[key]!.bytes.append(data)
            return nil
        }
        if let overflow {
            dataTask.cancel()
            overflow.continuation.resume(throwing: ReviewClientError.invalidResponse)
        }
    }

    func urlSession(_: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        guard let transfer = transfers.withLock({ $0.removeValue(forKey: task.taskIdentifier) })
        else { return }
        if let error {
            transfer.continuation.resume(throwing: error)
        } else if let http = task.response as? HTTPURLResponse {
            transfer.continuation.resume(returning: (http, transfer.bytes))
        } else {
            transfer.continuation.resume(throwing: ReviewClientError.invalidResponse)
        }
    }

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

/// The HTTP request and the subscription already carry the device identity at
/// this boundary. Pairing, validation, caching and decoding stay with the client.
protocol ReviewConnection: Sendable {
    func send(_ request: URLRequest, limit: Int) async throws -> (HTTPURLResponse, Data)
    func observe(
        _ request: URLRequest,
        changed: @escaping @Sendable () async -> Void,
    ) async throws
}

private final class URLReviewConnection: ReviewConnection {
    private let session: URLSession

    init(_ server: ReviewServer) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.timeoutIntervalForRequest = 15
        session = URLSession(
            configuration: configuration,
            delegate: ServiceTrust(server.fingerprint),
            delegateQueue: nil,
        )
    }

    deinit { session.invalidateAndCancel() }

    func send(_ request: URLRequest, limit: Int) async throws -> (HTTPURLResponse, Data) {
        guard let delegate = session.delegate as? ServiceTrust
        else { throw ReviewClientError.invalidResponse }
        return try await delegate.receive(session.dataTask(with: request), limit: limit)
    }

    func observe(
        _ request: URLRequest,
        changed: @escaping @Sendable () async -> Void,
    ) async throws {
        let socket = session.webSocketTask(with: request)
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

final class PairedTransport: ReviewTransport {
    private struct Saved: Sendable {
        let url: URL
        let tag: String
        let data: Data
        let next: String?
    }

    // Each instance belongs to one pairing. Only an authenticated 304 can
    // reuse a body. The durable offline store applies its own access policy.
    private let saved = Mutex<[Saved]>([])
    private let pairing: ReviewPairing
    private let connection: any ReviewConnection

    convenience init(_ pairing: ReviewPairing) {
        self.init(pairing, connection: URLReviewConnection(pairing.server))
    }

    init(_ pairing: ReviewPairing, connection: any ReviewConnection) {
        self.pairing = pairing
        self.connection = connection
    }

    static func redeem(
        server: ReviewServer,
        request: ReviewPairRequest,
    ) async throws -> ReviewPairing {
        try await redeem(server: server, request: request, connection: URLReviewConnection(server))
    }

    static func redeem(
        server: ReviewServer,
        request: ReviewPairRequest,
        connection: any ReviewConnection,
    ) async throws -> ReviewPairing {
        guard request.isValid else { throw ReviewClientError.invalidPairing }
        var outgoing = URLRequest(url: server.endpoint.appending(path: "api/pair"))
        outgoing.httpMethod = "POST"
        outgoing.setValue(ReviewBuild.id, forHTTPHeaderField: "X-Mr-Review-Build")
        outgoing.setValue("application/json", forHTTPHeaderField: "Content-Type")
        outgoing.httpBody = try JSONEncoder().encode(request)
        let result = try await receive(outgoing, connection: connection, operation: .pair)
        let receipt = try JSONDecoder().decode(ReviewPairReceipt.self, from: result.data)
        return try ReviewPairing(
            server: server,
            token: receipt.token,
            generation: receipt.generation,
        ).validated()
    }

    func request(
        _ path: [String],
        query: [URLQueryItem],
        socket: Bool,
    ) throws -> URLRequest {
        guard pairing.pendingDevice == nil || path == ["generation"]
        else { throw ReviewClientError.replacedStore }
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
        request.setValue(
            pairing.generation.service.uuidString,
            forHTTPHeaderField: "X-Mr-Review-Service",
        )
        request.setValue(
            pairing.generation.device.uuidString,
            forHTTPHeaderField: "X-Mr-Review-Device",
        )
        #if targetEnvironment(macCatalyst) || os(macOS)
            request.setValue("mac", forHTTPHeaderField: "X-Mr-Review-Platform")
        #else
            request.setValue("ios", forHTTPHeaderField: "X-Mr-Review-Platform")
        #endif
        request.setValue(Self.appVersion, forHTTPHeaderField: "X-Mr-Review-App")
        return request
    }

    private static let appVersion: String = {
        func field(_ name: String) -> String? {
            Bundle.main.object(forInfoDictionaryKey: name) as? String
        }
        let version = field("CFBundleShortVersionString") ?? "development"
        let build = field("CFBundleVersion") ?? "unknown"
        var label = "\(version) (\(build))"
        if let channel = field("InstallerChannel"), let run = field("InstallerRun"),
           let attempt = field("InstallerAttempt"), ![channel, run, attempt].contains("unknown")
        {
            label += " \(channel)/\(run)-\(attempt)"
        }
        return label.utf8.count <= 128 && label.utf8.allSatisfy { (32 ... 126).contains($0) }
            ? label : "development"
    }()

    func sendStorageReport(_ report: ClientStorageReport) async throws {
        let result = try await exchange(["storage-report"], body: JSONEncoder().encode(report))
        guard try JSONDecoder().decode(Bool.self, from: result.data) else {
            throw ReviewClientError.invalidResponse
        }
    }

    func recoverGeneration() async throws -> ReviewGeneration {
        let change = ReviewGenerationRequest(
            device: pairing.generation.device,
            replacement: pairing.pendingDevice,
        )
        let result = try await exchange(["generation"], body: JSONEncoder().encode(change))
        return try JSONDecoder().decode(ReviewGeneration.self, from: result.data)
    }

    func pull(_ query: PullQuery) async throws -> Data {
        if let read = ReadResource(query),
           let url = try request(read.path, query: read.query, socket: false).url,
           url.absoluteString.utf8.count <= 4096
        {
            return try await exchange(read.path, query: read.query).data
        }
        var outgoing = try request(["pulls"], query: [], socket: false)
        outgoing.httpMethod = "POST"
        outgoing.setValue("application/json", forHTTPHeaderField: "Content-Type")
        outgoing.httpBody = try JSONEncoder().encode(query)
        return try await Self.receive(
            outgoing,
            connection: connection,
            operation: .read,
        ).data
    }

    private func exchange(
        _ path: [String],
        query: [URLQueryItem] = [],
        body: Data? = nil,
    ) async throws -> (data: Data, next: String?, order: DiscussionOrder?) {
        var outgoing = try request(path, query: query, socket: false)
        if let body {
            outgoing.httpMethod = "POST"
            outgoing.setValue("application/json", forHTTPHeaderField: "Content-Type")
            outgoing.httpBody = body
        }
        guard let url = outgoing.url else { throw ReviewClientError.invalidResponse }
        let previous = body == nil ? saved.withLock { $0.first { $0.url == url } } : nil
        outgoing.setValue(previous?.tag, forHTTPHeaderField: "If-None-Match")
        let value = try await Self.receive(
            outgoing,
            connection: connection,
            operation: body == nil ? .read : .write,
            previous: previous,
        )
        if body == nil, let tag = value.tag {
            saved.withLock { entries in
                entries.removeAll { $0.url == url }
                entries.append(Saved(url: url, tag: tag, data: value.data, next: value.next))
                var bytes = entries.reduce(0) { $0 + $1.data.count }
                while entries.count > 64 || bytes > 8 * 1024 * 1024 {
                    bytes -= entries.removeFirst().data.count
                }
            }
        }
        return (value.data, value.next, value.order)
    }

    enum Operation {
        case pair
        case read
        case write
    }

    /// Another checkout behind the same Serve address may run the same build.
    /// An unknown credential there says nothing about the original registration.
    static func check(_ http: HTTPURLResponse, operation: Operation) throws {
        guard let build = http.value(forHTTPHeaderField: "X-Mr-Review-Build") else {
            if http.statusCode == 426 || http.statusCode == 200 || http.statusCode == 304 {
                throw ReviewClientError.differentBuild("unknown")
            }
            throw ReviewClientError.server(http.statusCode)
        }
        guard build == ReviewBuild.id else { throw ReviewClientError.differentBuild(build) }
        if http.statusCode == 409, http.value(forHTTPHeaderField: "X-Mr-Review-Reset") == "1" {
            throw ReviewClientError.replacedStore
        }
        switch http.statusCode {
            case 200: return
            case 401 where operation == .pair: throw ReviewClientError.invalidCode
            case 401 where http.value(forHTTPHeaderField: "X-Mr-Review-Revoked") == "1":
                throw ReviewClientError.rejected
            case 404: throw ReviewClientError.unavailable
            case 409 where operation == .read: throw ReviewClientError.changed
            case 400, 409, 413, 422:
                guard operation == .write else { throw ReviewClientError.server(http.statusCode) }
            default: throw ReviewClientError.server(http.statusCode)
        }
    }

    private static func receive(
        _ outgoing: URLRequest,
        connection: any ReviewConnection,
        operation: Operation,
        previous: Saved? = nil,
    ) async throws -> (data: Data, next: String?, tag: String?, order: DiscussionOrder?) {
        let limit = operation == .pair ? 4096 : 32 * 1024 * 1024
        let (http, data) = try await connection.send(outgoing, limit: limit)
        try Task.checkCancellation()
        guard data.count <= limit else { throw ReviewClientError.invalidResponse }
        let order = http.value(forHTTPHeaderField: DiscussionOrder.header)
            .flatMap(DiscussionOrder.init(headerValue:))
        let tag = http.value(forHTTPHeaderField: "ETag")
        let next = http.value(forHTTPHeaderField: "X-Mr-Review-Next")
        if http.statusCode == 304, let previous, tag == previous.tag,
           http.value(forHTTPHeaderField: "X-Mr-Review-Build") == ReviewBuild.id
        {
            guard data.isEmpty,
                  previous.next == next else { throw ReviewClientError.invalidResponse }
            return (previous.data, previous.next, previous.tag, order)
        }
        try check(http, operation: operation)
        if http.statusCode != 200 {
            let failure = try? JSONDecoder().decode(ReviewFailure.self, from: data)
            throw DiscussionError
                .conflict(failure?
                    .message ??
                    "The Mac declined this change. Refresh and check the original before trying again.")
        }
        // ReadResponse's validator covers the uncompressed bytes and the
        // continuation. Caching a partial body with its original tag would
        // allow every subsequent 304 to serve the same damaged copy.
        if outgoing.httpMethod == "GET" {
            let body = SHA256.hash(data: data).hex
            let continuation = SHA256.hash(data: Data((next ?? "").utf8)).hex
            guard tag == "W/\"\(body)-\(continuation)\""
            else { throw ReviewClientError.invalidResponse }
        } else if http.value(forHTTPHeaderField: "Content-Encoding") == nil,
                  http.expectedContentLength >= 0, http.expectedContentLength != data.count
        {
            // Progress images and oversized queries use POST. These have
            // no validator. Only compare lengths for an identity transfer.
            throw ReviewClientError.invalidResponse
        }
        return (data, next, tag, order)
    }

    func discussion(reviewID: String, revision: String?) async throws -> ReviewDiscussion {
        let query = revision.map { [URLQueryItem(name: "revision", value: $0)] } ?? []
        let result = try await exchange(["reviews", reviewID, "discussion"], query: query)
        var discussion = try JSONDecoder().decode(ReviewDiscussion.self, from: result.data)
        discussion.captureOrder = result.order
        return discussion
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

    func versions() async throws -> ReviewVersions? {
        try await JSONDecoder().decode(ReviewVersions.self, from: exchange(["changes"]).data)
    }

    func indexedChanges(since cursor: String?) async throws -> ReviewChanges {
        var query = [URLQueryItem(name: "refresh", value: "0")]
        if let cursor {
            query.append(.init(name: "since", value: cursor))
        }
        return try await JSONDecoder().decode(
            ReviewChanges.self,
            from: exchange(["sync"], query: query).data,
        )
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
        try await connection.observe(request(["events"], query: [], socket: true), changed: changed)
    }
}
