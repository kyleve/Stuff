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
        guard head.method == .get, head.authority == "127.0.0.1:\(port)",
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
        guard data.count <= 24 * 1024 * 1024 else { throw Access.unsupported }
        return reply(data, type: "application/json", status: .ok)
    }

    private static func failure(_ error: any Error, diagnostics: Diagnostics) -> Response {
        let status: HTTPResponse.Status
        let message: String
        if error is TransportProblem {
            status = .upgradeRequired
            message = "Install matching Mr Review builds."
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

    private func respond(_ request: Request) async -> Response {
        do {
            let token = try credentials(request.head)
            guard let target = request.head.path, target.utf8.count <= 4096,
                  let url = URLComponents(string: target), url.fragment == nil,
                  url.scheme == nil, url.host == nil else { throw Access.invalid }
            let path = url.percentEncodedPath
                .split(separator: "/", omittingEmptySubsequences: false).map(String.init)
            let query = url.queryItems ?? []
            if path == ["", "api", "sync"] {
                guard query.isEmpty || (query.count == 1 && query.first?.name == "since")
                else { throw Access.invalid }
                return try await Self.json(library.changes(token: token, since: query.first?.value))
            }
            guard path.count >= 4,
                  path.prefix(3) == ["", "api", "reviews"] else { throw Access.invalid }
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
                guard request.path == "/api/events", let token = try? credentials(request),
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
