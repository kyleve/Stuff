import Foundation
import HTTPTypes
import Hummingbird
import HummingbirdCore
import HummingbirdTLS
import HummingbirdWebSocket
import Logging
import MrReviewAPI
import NIOSSL
import ServiceLifecycle

private enum TransportProblem: Error {
    case mismatch
}

struct Listener: Sendable {
    enum Route: Sendable {
        case local(Int, Identity)
        case serve(ServeSocket)

        var pairing: PairingRoute {
            switch self {
                case .local: .local
                case .serve: .tailscale
            }
        }
    }

    let library: Library
    let route: Route

    private func checkRoute(_ head: HTTPRequest) throws {
        let fields = head.headerFields
        guard fields[.origin] == nil, fields[HTTPField.Name("Host")!] == nil,
              fields[HTTPField.Name("Tailscale-Funnel-Request")!] == nil
        else { throw Access.denied }
        let forwarded = fields[HTTPField.Name("X-Forwarded-Host")!]
        let scheme = fields[HTTPField.Name("X-Forwarded-Proto")!]
        switch route {
            case let .local(port, _):
                guard head.authority == "127.0.0.1:\(port)", forwarded == nil, scheme == nil
                else { throw Access.denied }
            case let .serve(proxy):
                // Serve uses localhost as the Unix backend authority. Its
                // forwarding headers describe the route and never grant access.
                let host = proxy.server.address
                guard head.authority == "localhost", scheme == "https",
                      forwarded == host || forwarded == host + ":443"
                else { throw Access.denied }
        }
        guard fields[HTTPField.Name("X-Mr-Review-Build")!] == ReviewBuild.id
        else { throw TransportProblem.mismatch }
    }

    private func credentials(_ head: HTTPRequest) throws -> String {
        try checkRoute(head)
        guard let value = head.headerFields[.authorization], value.hasPrefix("Bearer "),
              value.utf8.count == 71 else { throw Access.unauthorized }
        return String(value.dropFirst(7))
    }

    private func generation(_ head: HTTPRequest) -> ReviewGeneration? {
        let fields = head.headerFields
        guard let service = UUID(uuidString: fields[HTTPField.Name("X-Mr-Review-Service")!] ?? ""),
              let device = UUID(uuidString: fields[HTTPField.Name("X-Mr-Review-Device")!] ?? "")
        else { return nil }
        return ReviewGeneration(service: service, device: device)
    }

    private func observation(_ head: HTTPRequest) -> DeviceObservation {
        DeviceObservation(
            app: head.headerFields[HTTPField.Name("X-Mr-Review-App")!],
            platform: head.headerFields[HTTPField.Name("X-Mr-Review-Platform")!],
        )
    }

    private func pair(_ request: Request) async -> Response {
        do {
            try checkRoute(request.head)
            guard request.head.path == "/api/pair", request.headers[.authorization] == nil,
                  request.headers[.contentType]?.lowercased() == "application/json"
            else { throw Access.invalid }
            let submission: ReviewPairRequest
            do {
                let bytes = try await request.body.collect(upTo: 1024)
                submission = try JSONDecoder().decode(
                    ReviewPairRequest.self,
                    from: Data(bytes.readableBytesView),
                )
            } catch { throw Access.invalid }
            return try await Self.json(library.redeem(submission, on: route.pairing))
                .response(to: request.head)
        } catch {
            return Self.failure(error, diagnostics: library.diagnostics)
        }
    }

    private static func reply(_ data: Data, type: String, status: HTTPResponse.Status) -> Response {
        var headers: HTTPFields = [.contentType: type, .cacheControl: "no-store"]
        headers[HTTPField.Name("X-Content-Type-Options")!] = "nosniff"
        headers[HTTPField.Name("X-Mr-Review-Build")!] = ReviewBuild.id
        return Response(
            status: status,
            headers: headers,
            body: .init(byteBuffer: .init(bytes: data)),
        )
    }

    private static func json(_ value: some Encodable) throws -> ReadResponse {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(value)
        guard data.count <= ReviewDiscussion.responseByteLimit else { throw Access.unsupported }
        return ReadResponse(bytes: data, type: "application/json")
    }

    private static func failure(_ error: any Error, diagnostics: Diagnostics) -> Response {
        let status: HTTPResponse.Status
        let message: String
        if error is TransportProblem {
            status = .upgradeRequired
            message = "This service requires API \(ReviewBuild.id). Update the incompatible app or service."
        } else if error is StaleGeneration {
            status = .conflict
            message = "Review storage changed. Reconnect and check pending work before sending."
        } else if let issue = error as? DiscussionError {
            message = issue.localizedDescription
            switch issue {
                case .conflict: status = .conflict
                case .damaged: status = .serviceUnavailable
                case .invalid, .forbidden: status = .unprocessableContent
            }
        } else if let access = error as? Access {
            message = explanation(access)
            switch access {
                case .unauthorized, .revoked: status = .unauthorized
                case .denied: status = .forbidden
                case .missing: status = .notFound
                case .stale: status = .conflict
                case .unavailable: status = .serviceUnavailable
                case .invalid: status = .badRequest
                case .unsupported: status = .unprocessableContent
            }
        } else {
            diagnostics.record(.requestFailed, .zero)
            status = .serviceUnavailable
            message = "Review temporarily unavailable. Refresh the library."
        }
        guard let data = try? JSONEncoder().encode(ReviewFailure(message: message)) else {
            return Response(status: .internalServerError)
        }
        var response = reply(data, type: "application/json", status: status)
        if error is StaleGeneration {
            response.headers[HTTPField.Name("X-Mr-Review-Reset")!] = "1"
        }
        if error as? Access == .revoked {
            response.headers[HTTPField.Name("X-Mr-Review-Revoked")!] = "1"
        }
        return response
    }

    private func write(
        _ request: Request,
        path: [String],
        token: String,
        data: Data,
    ) async throws -> ReadResponse {
        guard path.count == 5, path.prefix(3) == ["", "api", "reviews"],
              ["drafts", "discussion", "answers", "batch"].contains(path[4]),
              request.headers[.contentType]?.lowercased() == "application/json"
        else { throw Access.invalid }
        try await library.selected(path[3], token: token)
        do {
            if path[4] == "answers" {
                let retry = try JSONDecoder().decode(ImmediateRetry.self, from: data)
                return try await Self.json(library.retry(id: path[3], token: token, request: retry))
            }
            if path[4] == "batch" {
                let requests = try JSONDecoder().decode([String].self, from: data)
                return try await Self.json(library.batch(
                    id: path[3],
                    token: token,
                    requests: requests,
                ))
            }
            if path[4] == "drafts" {
                let change = try JSONDecoder().decode(ReviewDraftChange.self, from: data)
                return try await Self.json(library.apply(id: path[3], token: token, change: change))
            }
            let mutation = try JSONDecoder().decode(DiscussionMutation.self, from: data)
            return try await Self.json(library.apply(id: path[3], token: token, mutation: mutation))
        } catch is DecodingError { throw Access.invalid }
    }

    private func pull(_ query: PullQuery, token: String) async throws -> ReadResponse {
        switch query {
            case let .syntax(request):
                switch request {
                    case let .patch(target, context):
                        return try await Self.json(library.pullSyntax(
                            target,
                            context: context,
                            token: token,
                        ))
                    case let .progress(target, part):
                        return try await Self.json(library.progressSyntax(
                            target,
                            part: part,
                            token: token,
                        ))
                    case let .snippet(language, source):
                        return try await Self.json(library.snippetSyntax(
                            language,
                            source: source,
                            token: token,
                        ))
                }
            case let .validate(association, reviewID):
                try await library.checkAssociation(association, reviewID: reviewID, token: token)
                return try Self.json(true)
            case let .progress(action):
                switch action {
                    case .version: return try await Self.json(library.progressVersion(token: token))
                    case let .read(review): return try await Self.json(library.progress(
                            review,
                            token: token,
                        ))
                    case let .write(request): return try await Self.json(library.writeProgress(
                            request,
                            token: token,
                        ))
                    case let .viewerOptions(target):
                        return try await Self.json(library.progressViewerOptions(
                            target,
                            token: token,
                        ))
                    case let .viewer(target, choiceID, side):
                        return try await Self.json(library.progressViewer(
                            target,
                            choiceID: choiceID,
                            side: side,
                            token: token,
                        ))
                    case let .compare(target): return try await Self.json(library.compareProgress(
                            target,
                            token: token,
                        ))
                    case let .image(target, part, side):
                        let asset = try await library.progressImage(
                            target,
                            part: part,
                            side: side,
                            token: token,
                        )
                        return ReadResponse(bytes: asset.bytes, type: asset.mediaType)
                }
            case let .verifyAlert(id): return try await Self.json(library.verifyAlert(
                    id,
                    token: token,
                ))
            case let .inbox(request): return try await Self.json(library.inbox(
                    request,
                    token: token,
                ))
            case let .setProtocolViewer(pin, enabled):
                try await library.setProtocolViewer(pin, enabled: enabled, token: token)
                return try Self.json(true)
            case let .viewers(pin, preview):
                return try await Self.json(library.pullViewers(pin, preview: preview, token: token))
            case let .viewer(pin, targetID, preview):
                return try await Self.json(library.pullViewer(
                    pin,
                    targetID: targetID,
                    preview: preview,
                    token: token,
                ))
            case .ruleVersion: return try await Self.json(library.ruleVersion(token: token))
            case let .rules(target, preview):
                return try await Self.json(library.pullRules(
                    target,
                    preview: preview,
                    token: token,
                ))
            case let .override(target, level, version):
                return try await Self.json(library.overrideRules(
                    target,
                    level: level,
                    version: version,
                    token: token,
                ))
            case let .preview(destination):
                return try await Self.json(library.previewRules(destination, token: token))
            case let .code(destination, operation):
                return try await ReadResponse(
                    bytes:
                    library.code(destination, operation: operation, token: token),
                    type: "application/json",
                )
            case .sources: return try await Self.json(library.pullSources(token: token))
            case .listings: return try await Self.json(library.pullCatalog(token: token))
            case let .open(id): return try await Self.json(PullReviewStart(library.pullReview(
                    id: id,
                    token: token,
                )))
            case let .openCurrent(id): return try await Self
            .json(PullReviewStart(library.pullReview(
                id: id,
                token: token,
                fresh: true,
            )))
            case let .pinned(destination): return try await Self
            .json(PullReviewStart(library.pinnedReview(
                destination,
                token: token,
            )))
            case let .files(request): return try await Self.json(library.pullFiles(
                    request,
                    token: token,
                ))
            case let .patch(target, context): return try await Self.json(library.pullPatch(
                    target,
                    context: context,
                    token: token,
                ))
            case let .document(target, side):
                return try await Self.json(library.pullDocument(target, side: side, token: token))
            case let .documentAsset(target, side, assetID):
                let asset = try await library.pullDocumentAsset(
                    target,
                    side: side,
                    assetID: assetID,
                    token: token,
                )
                return ReadResponse(bytes: asset.bytes, type: asset.mediaType)
            case let .image(target, side):
                let bytes = try await library.pullImage(target, side: side, token: token)
                return ReadResponse(bytes: bytes, type: "application/octet-stream")
        }
    }

    private func respond(_ request: Request) async -> Response {
        do {
            let token = try credentials(request.head)
            let generation = generation(request.head)
            let observation = observation(request.head)
            let negotiate = request.head.method == .post && request.head.path == "/api/generation"
            if negotiate {
                _ = try await library.authorize(token)
            } else {
                try await library.authorize(token, generation: generation)
            }
            let data: Data
            if request.head.method == .post {
                guard request.headers[.contentType]?.lowercased() == "application/json"
                else { throw Access.invalid }
                let limit = switch request.head.path {
                    case "/api/pulls": 4 * 1024 * 1024
                    case "/api/storage-report": 4096
                    default: DiscussionCommand.limit
                }
                do {
                    let bytes = try await request.body.collect(upTo: negotiate ? 1024 : limit)
                    data = Data(bytes.readableBytesView)
                } catch { throw Access.invalid }
            } else {
                data = Data()
            }
            let response: ReadResponse
            if negotiate {
                let change: ReviewGenerationRequest
                do { change = try JSONDecoder().decode(ReviewGenerationRequest.self, from: data) }
                catch { throw Access.invalid }
                response = try await Self.json(library.negotiate(
                    token: token,
                    request: change,
                    observation: observation,
                ))
            } else {
                response = try await library.dispatch(
                    token: token,
                    generation: generation,
                    observation: observation,
                ) {
                    try await resource(request, token: token, data: data)
                }
            }
            return response.response(to: request.head)
        } catch {
            return Self.failure(error, diagnostics: library.diagnostics)
        }
    }

    private func resource(
        _ request: Request,
        token: String,
        data: Data,
    ) async throws -> ReadResponse {
        guard let target = request.head.path, target.utf8.count <= 4096,
              let url = URLComponents(string: target), url.fragment == nil,
              url.scheme == nil, url.host == nil else { throw Access.invalid }
        let path = url.percentEncodedPath
            .split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        let query = url.queryItems ?? []
        if request.head.method == .post {
            guard query.isEmpty else { throw Access.invalid }
            if path == ["", "api", "storage-report"] {
                let report: ClientStorageReport
                do { report = try JSONDecoder().decode(ClientStorageReport.self, from: data) }
                catch { throw Access.invalid }
                try await library.receiveStorageReport(report, token: token)
                return try Self.json(true)
            }
            if path == ["", "api", "pulls"] {
                let query: PullQuery
                do { query = try JSONDecoder().decode(PullQuery.self, from: data) }
                catch { throw Access.invalid }
                return try await pull(query, token: token)
            }
            return try await write(request, path: path, token: token, data: data)
        }
        guard request.head.method == .get else { throw Access.denied }
        if path == ["", "api", "changes"], query.isEmpty {
            return try await Self.json(library.versions(token: token))
        }
        if path.starts(with: ["", "api"]),
           let operation = ReadResource.parse(path: Array(path.dropFirst(2)), query: query)
        {
            _ = try await library.authorize(token)
            return try await pull(operation, token: token)
        }
        if path == ["", "api", "sync"] {
            let indexed = query.contains(URLQueryItem(name: "refresh", value: "0"))
            let cursor = query.first { $0.name == "since" }?.value
            guard query.count == (indexed ? 1 : 0) + (cursor == nil ? 0 : 1)
            else { throw Access.invalid }
            return try await Self.json(library.changes(
                token: token,
                since: cursor,
                refresh: !indexed,
            ))
        }
        guard path.count >= 4,
              path.prefix(3) == ["", "api", "reviews"] else { throw Access.invalid }
        if path.count == 5, path[4] == "answers", query.isEmpty {
            return try await Self.json(library.answers(id: path[3], token: token))
        }
        if path.count == 5, path[4] == "clearance", query.isEmpty {
            return try await Self.json(library.clearance(id: path[3], token: token))
        }
        if path.count == 5, path[4] == "drafts", query.isEmpty {
            return try await Self.json(library.drafts(id: path[3], token: token))
        }
        if path.count == 5, path[4] == "discussion" {
            guard query.isEmpty || (query.count == 1 && query[0].name == "revision" &&
                !(query[0].value ?? "").isEmpty) else { throw Access.invalid }
            var discussion = try await library.discussion(
                id: path[3],
                token: token,
                revision: query.first?.value,
            )
            // Revalidation can confirm identical content at a later point in
            // time. Keep capture order out of the ETag and send it on 304 too.
            let order = discussion.captureOrder
            discussion.captureOrder = nil
            var response = try Self.json(discussion)
            response.discussionOrder = order
            return response
        }
        if path.count == 7, path[4] == "discussion", path[5] == "evidence", query.isEmpty {
            let asset = try await library.evidence(id: path[3], token: token, digest: path[6])
            return ReadResponse(bytes: asset.bytes, type: asset.mediaType)
        }
        if path.count == 5, path[4] == "history" {
            var fields: [String: String] = [:]
            for item in query {
                guard ["digest", "after"].contains(item.name), fields[item.name] == nil,
                      let value = item.value, !value.isEmpty else { throw Access.invalid }
                fields[item.name] = value
            }
            let page = try await library.history(
                id: path[3],
                token: token,
                digest: fields["digest"],
                after: fields["after"],
            )
            return ReadResponse(bytes: page.bytes, type: "application/json", next: page.next)
        }
        let revisions = query.filter { $0.name == "revision" }
        let digests = query.filter { $0.name == "digest" }
        guard digests.count == 1, let digest = digests.first?.value, !digest.isEmpty,
              revisions.count <= 1, query.count == revisions.count + digests.count,
              revisions.allSatisfy({ !($0.value ?? "").isEmpty }) else { throw Access.invalid }
        let revision = revisions.first?.value
        if path.count == 4 {
            return try await Self.json(library.content(
                id: path[3],
                revision: revision,
                digest: digest,
                token: token,
            ))
        }
        guard path.count == 6, path[4] == "assets" else { throw Access.invalid }
        let asset = try await library.asset(
            id: path[3],
            assetID: path[5],
            revision: revision,
            digest: digest,
            token: token,
        )
        return ReadResponse(bytes: asset.bytes, type: asset.mediaType)
    }

    func router() -> Router<BasicRequestContext> {
        let router = Router()
        router.post("/api/pair") { request, _ in await pair(request) }
        router.post("/api/storage-report") { request, _ in await respond(request) }
        router.post("/api/generation") { request, _ in await respond(request) }
        router.post("/api/pulls") { request, _ in await respond(request) }
        router.get("/api/changes") { request, _ in await respond(request) }
        router.get("/api/inbox") { request, _ in await respond(request) }
        router.get("/api/repositories") { request, _ in await respond(request) }
        router.get("/api/pulls") { request, _ in await respond(request) }
        router.get("/api/pulls/:owner/:repo/:number") { request, _ in await respond(request) }
        router
            .get("/api/pulls/:owner/:repo/:number/current") { request, _ in await respond(request) }
        router.get("/api/progress") { request, _ in await respond(request) }
        router.get("/api/progress/version") { request, _ in await respond(request) }
        router.get("/api/rules/version") { request, _ in await respond(request) }
        router.get("/api/comparisons") { request, _ in await respond(request) }
        router.get("/api/comparisons/files") { request, _ in await respond(request) }
        router.get("/api/comparisons/patch") { request, _ in await respond(request) }
        router.get("/api/comparisons/document") { request, _ in await respond(request) }
        router.get("/api/comparisons/document-asset") { request, _ in await respond(request) }
        router.get("/api/comparisons/image") { request, _ in await respond(request) }
        router.get("/api/comparisons/viewers") { request, _ in await respond(request) }
        router.get("/api/comparisons/viewer") { request, _ in await respond(request) }
        router.get("/api/comparisons/rules") { request, _ in await respond(request) }
        router.get("/api/comparisons/threads") { request, _ in await respond(request) }
        router.get("/api/sync") { request, _ in await respond(request) }
        router.get("/api/reviews/:id/answers") { request, _ in await respond(request) }
        router.post("/api/reviews/:id/answers") { request, _ in await respond(request) }
        router.post("/api/reviews/:id/batch") { request, _ in await respond(request) }
        router.get("/api/reviews/:id/clearance") { request, _ in await respond(request) }
        router.get("/api/reviews/:id/discussion") { request, _ in await respond(request) }
        router.post("/api/reviews/:id/discussion") { request, _ in await respond(request) }
        router
            .get("/api/reviews/:id/discussion/evidence/:digest") { request, _ in
                await respond(request)
            }
        router.get("/api/reviews/:id/drafts") { request, _ in await respond(request) }
        router.post("/api/reviews/:id/drafts") { request, _ in await respond(request) }
        router.get("/api/reviews/:id/history") { request, _ in await respond(request) }
        router.get("/api/reviews/:id") { request, _ in await respond(request) }
        router.get("/api/reviews/:id/assets/:asset") { request, _ in await respond(request) }
        // A rejected WebSocket upgrade is closed by the transport with HTTP 400.
        router.get("/api/events") { request, _ in await respond(request) }
        return router
    }

    /// Permission can change after the upgrade or while a refresh waits
    /// in the coalescing stream. Check it again just before each delivery.
    struct EventAccess: Sendable {
        fileprivate let library: Library
        fileprivate let token: String
        fileprivate let generation: ReviewGeneration

        func subscribe() async throws -> AsyncThrowingMapSequence<AsyncStream<Void>, Void> {
            let hints = try await library.subscribe(token: token, generation: generation)
            return hints.map { _ in
                _ = try await library.authorize(token, generation: generation)
            }
        }
    }

    func authorizeEvents(_ request: HTTPRequest) async throws -> EventAccess {
        guard request.method == .get, request.path == "/api/events",
              let generation = generation(request) else { throw Access.denied }
        let token = try credentials(request)
        try await library.authorize(token, generation: generation)
        return EventAccess(library: library, token: token, generation: generation)
    }

    func application(
        logger: Logging.Logger,
        bound: AsyncStream<Void>.Continuation,
    ) throws -> some Service {
        let http = HTTPServerBuilder.http1WebSocketUpgrade(
            configuration: .init(ws: .init(maxFrameSize: 1024, closeTimeout: .seconds(2))),
        ) { request, _, _ in
            guard let access = try? await authorizeEvents(request) else { return .dontUpgrade }
            return .upgrade([:]) { inbound, outbound, _ in
                let hints = try await access.subscribe()
                try await withThrowingTaskGroup(of: Void.self) { group in
                    group.addTask {
                        for try await _ in inbound {
                            break
                        }
                    }
                    group.addTask {
                        for try await _ in hints {
                            try await outbound.write(.text("refresh"))
                        }
                    }
                    defer { group.cancelAll() }
                    _ = try await group.next()
                    try await outbound.close(.normalClosure, reason: nil)
                }
            }
        }
        let address: BindAddress
        let server: HTTPServerBuilder
        switch route {
            case let .local(port, identity):
                address = .hostname("127.0.0.1", port: port)
                let tls = TLSConfiguration.makeServerConfiguration(
                    certificateChain: [.certificate(identity.certificate)],
                    privateKey: .privateKey(identity.key),
                )
                server = try .tls(http, tlsConfiguration: tls)
            case let .serve(proxy):
                address = .unixDomainSocket(path: proxy.path)
                server = http
        }
        return Application(
            router: router(),
            server: server,
            configuration: .init(address: address),
            onServerRunning: { _ in bound.yield(()) },
            logger: logger,
        )
    }
}
