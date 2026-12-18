import Foundation
import HTTPTypes
import Hummingbird
import HummingbirdTesting
@testable import MrReviewCore
@testable import MrReviewServiceCore
import Synchronization

/// One connection per device. Faults operate on the client request or the
/// encoded response. The same service responder handles all unmodified traffic.
final class WorldConnection: ReviewConnection {
    private let observers = Mutex<[UUID: Task<Void, any Error>]>([:])
    private struct Endpoint {
        let listener: Listener
        let router: RouterResponder<BasicRequestContext>

        init(_ listener: Listener) {
            self.listener = listener
            router = listener.router().buildResponder()
        }
    }

    private let endpoint: Mutex<Endpoint>

    func reconnect(to listener: Listener) {
        endpoint.withLock { $0 = Endpoint(listener) }
    }

    private let prepare: @Sendable (URLRequest) async throws -> URLRequest
    private let received: @Sendable (URLRequest) async throws -> Void
    private let deliver: @Sendable (URLRequest, HTTPURLResponse, Data) async throws
        -> (HTTPURLResponse, Data)
    private let finished: @Sendable () -> Void
    private let signal: @Sendable (Bool, @escaping @Sendable () async -> Void) async throws -> Void

    init(
        listener: Listener,
        prepare: @escaping @Sendable (URLRequest) async throws -> URLRequest = { $0 },
        received: @escaping @Sendable (URLRequest) async throws -> Void = { _ in },
        deliver: @escaping @Sendable (URLRequest, HTTPURLResponse, Data) async throws
            -> (HTTPURLResponse, Data) = { _, response, bytes in (response, bytes) },
        finished: @escaping @Sendable () -> Void = {},
        signal: @escaping @Sendable (Bool, @escaping @Sendable () async -> Void) async throws
            -> Void = { _, changed in await changed() },
    ) {
        endpoint = Mutex(Endpoint(listener))
        self.prepare = prepare
        self.received = received
        self.deliver = deliver
        self.finished = finished
        self.signal = signal
    }

    private func head(_ request: URLRequest) throws -> HTTPRequest {
        guard let url = request.url, let rawMethod = request.httpMethod,
              let method = HTTPRequest.Method(rawMethod)
        else { throw ReviewClientError.invalidResponse }
        var head = HTTPRequest(method: method, url: url)
        for (key, value) in request.allHTTPHeaderFields ?? [:] {
            guard let name = HTTPField.Name(key) else { throw ReviewClientError.invalidResponse }
            head.headerFields[name] = value
        }
        return head
    }

    func send(_ request: URLRequest, limit: Int) async throws -> (HTTPURLResponse, Data) {
        defer { finished() }
        let outgoing = try await prepare(request)
        try Task.checkCancellation()
        let head = try head(outgoing)
        guard let url = outgoing.url, head.scheme == "https", let path = head.path
        else { throw ReviewClientError.invalidResponse }

        // The router client supplies http://localhost. Restore the actual
        // authority for this request, including a deliberately incorrect port.
        let router = endpoint.withLock { $0.router }
        let responder = CallbackResponder<BasicRequestContext> { incoming, context in
            var original = incoming.head
            original.scheme = head.scheme
            original.authority = head.authority
            let forwarded = Request(head: original, body: incoming.body)
            try await self.received(outgoing)
            return try await router.respond(to: forwarded, context: context)
        }
        let response = try await Application(responder: responder).test(.router) { client in
            try await client.executeRequest(
                uri: path,
                method: head.method,
                headers: head.headerFields,
                body: outgoing.httpBody.map { ByteBuffer(bytes: $0) },
            )
        }
        try Task.checkCancellation()
        var headers = [String: String]()
        for field in response.headers {
            headers[field.name.rawName] = field.value
        }
        guard response.body.readableBytes <= limit,
              let http = HTTPURLResponse(
                  url: url,
                  statusCode: response.status.code,
                  httpVersion: "HTTP/1.1",
                  headerFields: headers,
              )
        else { throw ReviewClientError.invalidResponse }
        return try await deliver(outgoing, http, Data(response.body.readableBytesView))
    }

    func observe(
        _ request: URLRequest,
        changed: @escaping @Sendable () async -> Void,
    ) async throws {
        // Cancelling the socket must leave the session's observation loop alive
        // so its ordinary reconnect delay and the original pairing still apply.
        let id = UUID()
        let task = observers.withLock { observers in
            let task = Task { try await self.listen(request, changed: changed) }
            observers[id] = task
            return task
        }
        defer { observers.withLock { $0[id] = nil } }
        try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    var observerCount: Int {
        observers.withLock { $0.count }
    }

    func disconnect() {
        let tasks = observers.withLock { Array($0.values) }
        for task in tasks {
            task.cancel()
        }
    }

    private func listen(
        _ request: URLRequest,
        changed: @escaping @Sendable () async -> Void,
    ) async throws {
        try Task.checkCancellation()
        let head = try head(request)
        guard head.scheme == "wss" else { throw ReviewClientError.invalidResponse }
        let listener = endpoint.withLock { $0.listener }
        let access = try await listener.authorizeEvents(head)
        var initial = true
        let hints = try await access.subscribe()
        for try await _ in hints {
            try Task.checkCancellation()
            try await signal(initial, changed)
            initial = false
        }
        try Task.checkCancellation()
    }
}
