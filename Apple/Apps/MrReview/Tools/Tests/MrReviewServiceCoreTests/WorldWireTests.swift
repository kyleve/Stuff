import Foundation
import MrReviewAPI
@testable import MrReviewCore
import Synchronization
import Testing

extension ReviewTestWorld {
    func checkInterruptedProgressImage(_ target: ProgressTarget, part: Int) async throws {
        let grant = try #require(phone.session.grant)
        let connection = WorldConnection(listener: listener, deliver: { request, response, data in
            #expect(request.httpMethod == "POST")
            #expect(response.statusCode == 200)
            #expect(response.expectedContentLength == data.count)
            return (response, Data(data.dropLast()))
        })
        let client = PairedTransport(grant.pairing, connection: connection)
        await #expect(throws: ReviewClientError.invalidResponse) {
            try await client.pull(.progress(.image(target, part: part, side: .old)))
        }
    }
}

@MainActor
struct ReviewTestWorldTestsWire {
    private enum Failure: CaseIterable {
        case missingBuild
        case differentTag
        case differentContinuation
        case unconfirmed
        case busy

        var error: ReviewClientError {
            switch self {
                case .missingBuild: .differentBuild("unknown")
                case .differentTag: .server(304)
                case .differentContinuation: .invalidResponse
                case .unconfirmed: .server(401)
                case .busy: .server(503)
            }
        }

        func change(_ http: HTTPURLResponse) throws -> HTTPURLResponse {
            #expect(http.statusCode == 304)
            var fields = try #require(http.allHeaderFields as? [String: String])
            let build = try #require(fields.keys.first { $0.lowercased() == "x-mr-review-build" })
            let tag = try #require(fields.keys.first { $0.lowercased() == "etag" })
            var status = 304
            switch self {
                case .missingBuild: fields[build] = nil
                case .differentTag: fields[tag] = "other"
                case .differentContinuation: fields["X-Mr-Review-Next"] = "wrong-page"
                case .unconfirmed: status = 401
                case .busy: status = 503
            }
            let url = try #require(http.url)
            return try #require(HTTPURLResponse(
                url: url,
                statusCode: status,
                httpVersion: "HTTP/1.1",
                headerFields: fields,
            ))
        }
    }

    @Test func conditionalReadRequiresTheSamePageAndConfirmedAuthority() async throws {
        try await ReviewTestWorld.run { world in
            let id = world.planID
            let pairing = try #require(world.mac.session.grant?.pairing)
            for fault in Failure.allCases {
                let statuses = Mutex<[Int]>([])
                let connection = WorldConnection(
                    listener: world.listener,
                    deliver: { _, response, data in
                        let inject = statuses.withLock {
                            $0.append(response.statusCode)
                            return $0.count == 2
                        }
                        return try (inject ? fault.change(response) : response, data)
                    },
                )
                let client = PairedTransport(pairing, connection: connection)
                let good = try await client.discussion(reviewID: id, revision: nil)
                await #expect(throws: fault.error) { try await client.discussion(
                    reviewID: id,
                    revision: nil,
                ) }
                let recovered = try await client.discussion(reviewID: id, revision: nil)
                #expect(recovered.digest == good.digest)
                #expect(recovered.captureOrder != nil)
                #expect(statuses.withLock { $0 } == [200, 304, 304])
            }
        }
    }
}
