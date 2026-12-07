import Foundation
import HTTPTypes
import Hummingbird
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
    let library: Library
    let port: Int

    private func credentials(_ head: HTTPRequest) throws -> String {
        guard head.authority == "127.0.0.1:\(port)",
              head.headerFields[.origin] == nil,
              head.headerFields[HTTPField.Name("Host")!] == nil else { throw Access.denied }
        guard head.headerFields[HTTPField.Name("X-Mr-Review-Build")!] == ReviewBuild.id else {
            throw TransportProblem.mismatch
        }
        guard let value = head.headerFields[.authorization], value.hasPrefix("Bearer "),
              value.utf8.count == 71 else { throw Access.revoked }
        return String(value.dropFirst(7))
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

    private static func json(_ value: some Encodable) throws -> Response {
        let data = try JSONEncoder().encode(value)
        guard data.count <= ReviewDiscussion.responseByteLimit else { throw Access.unsupported }
        return reply(data, type: "application/json", status: .ok)
    }

    private static func failure(_ error: any Error, diagnostics: Diagnostics) -> Response {
        let status: HTTPResponse.Status
        let message: String
        if error is TransportProblem {
            status = .upgradeRequired
            message = "Install matching Mr Review builds."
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
                case .revoked: status = .unauthorized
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
        return reply(data, type: "application/json", status: status)
    }

    private func write(_ request: Request, path: [String], token: String) async throws -> Response {
        guard path.count == 5, path.prefix(3) == ["", "api", "reviews"],
              ["drafts", "discussion", "answers", "batch"].contains(path[4]),
              request.headers[.contentType]?.lowercased() == "application/json"
        else { throw Access.invalid }
        try await library.writable(path[3], token: token)
        let data: Data
        do {
            let bytes = try await request.body.collect(upTo: DiscussionCommand.limit)
            data = Data(bytes.readableBytesView)
        } catch { throw Access.invalid }
        // A device may have been revoked while streaming the body. Both apply
        // methods recheck the grant and checkout on the serial executor.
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

    private func respond(_ request: Request) async -> Response {
        do {
            let token = try credentials(request.head)
            guard let target = request.head.path, target.utf8.count <= 4096,
                  let url = URLComponents(string: target), url.fragment == nil,
                  url.scheme == nil, url.host == nil else { throw Access.invalid }
            let path = url.percentEncodedPath
                .split(separator: "/", omittingEmptySubsequences: false).map(String.init)
            let query = url.queryItems ?? []
            if request.head.method == .post {
                guard query.isEmpty else { throw Access.invalid }
                return try await write(request, path: path, token: token)
            }
            guard request.head.method == .get else { throw Access.denied }
            if path == ["", "api", "sync"] {
                guard query.isEmpty || (query.count == 1 && query.first?.name == "since")
                else { throw Access.invalid }
                return try await Self.json(library.changes(token: token, since: query.first?.value))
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
                return try await Self.json(library.discussion(
                    id: path[3],
                    token: token,
                    revision: query.first?.value,
                ))
            }
            if path.count == 7, path[4] == "discussion", path[5] == "evidence", query.isEmpty {
                let asset = try await library.evidence(id: path[3], token: token, digest: path[6])
                return Self.reply(asset.bytes, type: asset.mediaType, status: .ok)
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
                var response = Self.reply(page.bytes, type: "application/json", status: .ok)
                response.headers[HTTPField.Name("X-Mr-Review-Next")!] = page.next
                return response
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
            return Self.reply(asset.bytes, type: asset.mediaType, status: .ok)
        } catch {
            return Self.failure(error, diagnostics: library.diagnostics)
        }
    }

    func application(identity: Identity, logger: Logging.Logger) throws -> some Service {
        let router = Router()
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
        let tls = TLSConfiguration.makeServerConfiguration(
            certificateChain: [.certificate(identity.certificate)],
            privateKey: .privateKey(identity.key),
        )
        return try Application(
            router: router,
            server: .tls(.http1WebSocketUpgrade(
                configuration: .init(ws: .init(maxFrameSize: 1024, closeTimeout: .seconds(2))),
            ) { request, _, _ in
                guard request.method == .get, request.path == "/api/events",
                      let token = try? credentials(request),
                      await (try? library.authorize(token)) != nil else { return .dontUpgrade }
                return .upgrade([:]) { inbound, outbound, _ in
                    let hints = try await library.subscribe(token: token)
                    try await withThrowingTaskGroup(of: Void.self) { group in
                        group.addTask {
                            for try await _ in inbound {
                                break
                            }
                        }
                        group.addTask {
                            for await _ in hints {
                                _ = try await library.authorize(token)
                                try await outbound.write(.text("refresh"))
                            }
                        }
                        defer { group.cancelAll() }
                        _ = try await group.next()
                        try await outbound.close(.normalClosure, reason: nil)
                    }
                }
            }, tlsConfiguration: tls),
            configuration: .init(address: .hostname("127.0.0.1", port: port)),
            onServerRunning: { _ in
                do {
                    try await library.start(port: port)
                    FileHandle.standardError
                        .write(
                            Data(
                                "Mr Review is ready. Use ./mr-review pair to connect. Stop with Ctrl-C.\n"
                                    .utf8,
                            ),
                        )
                } catch {
                    library.diagnostics.record(.startupFailed, .zero)
                    await library.shutdown()
                }
            },
            logger: logger,
        )
    }
}
