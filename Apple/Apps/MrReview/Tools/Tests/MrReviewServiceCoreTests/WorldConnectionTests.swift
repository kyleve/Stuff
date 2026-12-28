import Foundation
import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewServiceCore
import Synchronization
import Testing

@MainActor
struct ReviewTestWorldTestsConnection {
    /// Start with the same valid mutation in each case. The unmodified control
    /// proves the checkout, pairing and anchor would have permitted a write.
    @Test func requestFailuresPrecedeTheWrite() async throws {
        try await ReviewTestWorld.run { world in
            let grant = try #require(world.phone.session.grant)
            let id = world.planID
            let mutation = try await world.post("Check the destination")
            let statuses = Mutex<[Int]>([])
            for fault in RequestFault.allCases {
                let connection = WorldConnection(
                    listener: world.listener,
                    prepare: { try fault.modify($0) },
                    deliver: { _, response, bytes in
                        statuses.withLock { $0.append(response.statusCode) }
                        return (response, bytes)
                    },
                )
                let client = PairedTransport(grant.pairing, connection: connection)
                do {
                    _ = try await client.send(reviewID: id, mutation: mutation)
                    Issue.record("A damaged request was accepted.")
                } catch ReviewClientError.server(403) {
                    #expect(fault == .port)
                } catch ReviewClientError.server(426) {
                    #expect(fault == .build)
                } catch ReviewClientError.server(404) {
                    #expect(fault == .path || fault == .method)
                } catch DiscussionError.conflict {
                    #expect(fault == .body || fault == .query)
                }
                #expect(try world.saved().isEmpty)
            }
            #expect(statuses.withLock { $0 } == [403, 426, 400, 404, 404, 400])
            let receipt = try await grant.transport.send(reviewID: id, mutation: mutation)
            try await world.settle()
            #expect(!receipt.replayed)
            #expect(try world.saved().map(\.id) == [mutation.id])
        }
    }

    private enum RequestFault: CaseIterable {
        case port
        case build
        case body
        case path
        case method
        case query

        func modify(_ request: URLRequest) throws -> URLRequest {
            var copy = request
            switch self {
                case .port:
                    let url = try #require(request.url)
                    var parts = try #require(URLComponents(
                        url: url,
                        resolvingAgainstBaseURL: false,
                    ))
                    parts.port = url.port == 8790 ? 8791 : 8790
                    copy.url = parts.url
                case .build:
                    copy.setValue("other", forHTTPHeaderField: "X-Mr-Review-Build")
                case .body:
                    let bytes = try #require(request.httpBody)
                    copy.httpBody = bytes.dropLast()
                case .path:
                    copy.url?.append(path: "unexpected")
                case .method:
                    copy.httpMethod = "PUT"
                case .query:
                    copy.url?.append(queryItems: [URLQueryItem(name: "revision", value: "unknown")])
            }
            return copy
        }
    }

    @Test func staleScanAfterSavingCanOnlyRetryTheSameComment() async throws {
        let failCheckpoint = Mutex(false)
        try await ReviewTestWorld.run(beforeCheckpoint: {
            if failCheckpoint.withLock({ $0 }) {
                throw Access.stale
            }
        }) { world in
            let transport = try #require(world.phone.session.grant?.transport)
            let send = try await world.post("Keep the original receipt")
            failCheckpoint.withLock { $0 = true }
            await #expect(throws: ReviewClientError.server(503)) {
                try await transport.send(reviewID: world.planID, mutation: send)
            }
            failCheckpoint.withLock { $0 = false }
            #expect(try world.saved().map(\.id) == [send.id])

            let replay = try await transport.send(reviewID: world.planID, mutation: send)
            #expect(replay.replayed && replay.eventID == send.id)
            #expect(try world.saved().map(\.id) == [send.id])
        }
    }

    @Test func changedBuildCannotAuthorizeCachedDiscussion() async throws {
        try await ReviewTestWorld.run { world in
            let pairing = try #require(world.phone.session.grant?.pairing)
            let statuses = Mutex<[Int]>([])
            let changeBuild = Mutex(false)
            let connection = WorldConnection(
                listener: world.listener,
                deliver: { request, http, bytes in
                    guard request.httpMethod == "GET", request.url?.lastPathComponent == "discussion"
                    else { return (http, bytes) }
                    statuses.withLock { $0.append(http.statusCode) }
                    guard http.statusCode == 304,
                          request.value(forHTTPHeaderField: "If-None-Match") != nil,
                          changeBuild.withLock({ pending in
                              defer { pending = false }
                              return pending
                          })
                    else { return (http, bytes) }
                    #expect(bytes.isEmpty)
                    var fields = try #require(http.allHeaderFields as? [String: String])
                    let key = try #require(fields.keys
                        .first { $0.lowercased() == "x-mr-review-build" })
                    fields[key] = "other"
                    let url = try #require(http.url)
                    let changed = try #require(HTTPURLResponse(
                        url: url,
                        statusCode: http.statusCode,
                        httpVersion: "HTTP/1.1",
                        headerFields: fields,
                    ))
                    return (changed, bytes)
                },
            )
            let client = PairedTransport(pairing, connection: connection)
            let id = world.planID
            let first = try await client.discussion(reviewID: id, revision: nil)
            changeBuild.withLock { $0 = true }
            await #expect(throws: ReviewClientError.differentBuild("other")) {
                try await client.discussion(reviewID: id, revision: nil)
            }
            #expect(!changeBuild.withLock { $0 })
            let recovered = try await client.discussion(reviewID: id, revision: nil)
            #expect(recovered.digest == first.digest)
            #expect(statuses.withLock { $0 } == [200, 304, 304])
        }
    }
}
