import Foundation
import MrReviewAPI
@testable import MrReviewCore
import Testing

struct ReviewSessionTests {
    @Test func restoringRequiresANewDeviceCredentialAndValidServer() throws {
        let token = String(repeating: "a", count: 64)
        let legacy = #"{"endpoint":"https://127.0.0.1:8787","fingerprint":"\#(token)","token":"\#(token)","canWrite":true}"#
        #expect(throws: ReviewClientError.invalidPairing) { try ReviewPairing.parse(legacy) }
        let untrusted = #"{"server":"https://other.example","token":"\#(token)"}"#
        #expect(throws: ReviewClientError.invalidPairing) { try ReviewPairing.parse(untrusted) }
        let server = try ReviewServer(address: "mini.example.ts.net")
        for candidate in ["012345", token, token + "\n"] {
            let value = ReviewPairing(
                server: server,
                token: candidate,
                generation: .init(service: UUID(), device: UUID()),
            )
            let text = try String(decoding: JSONEncoder().encode(value), as: UTF8.self)
            if candidate == token {
                #expect(try ReviewPairing.parse(text) == value)
            } else {
                #expect(throws: ReviewClientError.invalidPairing) { try ReviewPairing.parse(text) }
            }
        }
    }

    @Test func transportBindsBothStoresAndRefusesOrdinaryRequestsDuringReplacement() throws {
        let generation = ReviewGeneration(service: UUID(), device: UUID())
        let pairing = try ReviewPairing(
            server: ReviewServer(address: "mini.example.ts.net"),
            token: "private",
            generation: generation,
        )
        let client = PairedTransport(pairing)
        for socket in [false, true] {
            let request = try client.request(
                [socket ? "events" : "sync"],
                query: [],
                socket: socket,
            )
            #expect(request.value(forHTTPHeaderField: "X-Mr-Review-Build") == ReviewBuild.id)
            #expect(request.value(forHTTPHeaderField: "X-Mr-Review-Service") == generation.service
                .uuidString)
            #expect(request.value(forHTTPHeaderField: "X-Mr-Review-Device") == generation.device
                .uuidString)
            #expect(request.value(forHTTPHeaderField: "X-Mr-Review-App") != nil)
        }
        let pending = PairedTransport(pairing.preparingReset())
        #expect(throws: ReviewClientError.replacedStore) {
            try pending.request(["pulls"], query: [], socket: false)
        }
        _ = try pending.request(["generation"], query: [], socket: false)
        let reset = try #require(HTTPURLResponse(
            url: pairing.endpoint,
            statusCode: 409,
            httpVersion: nil,
            headerFields: ["X-Mr-Review-Build": ReviewBuild.id, "X-Mr-Review-Reset": "1"],
        ))
        #expect(throws: ReviewClientError.replacedStore) {
            try PairedTransport.check(reset, operation: .write)
        }
    }

    @Test func distinguishProxyFailuresFromBadCodesAndRevokedDevices() throws {
        let endpoint = try ReviewServer(address: "mini.example.ts.net").endpoint
        func response(
            _ status: Int,
            build: String?,
            revoked: Bool = false,
        ) throws -> HTTPURLResponse {
            var headers = ["X-Mr-Review-Build": build].compactMapValues { $0 }
            if revoked {
                headers["X-Mr-Review-Revoked"] = "1"
            }
            return try #require(HTTPURLResponse(
                url: endpoint,
                statusCode: status,
                httpVersion: "HTTP/1.1",
                headerFields: headers,
            ))
        }
        let refusal = try response(401, build: ReviewBuild.id)
        #expect(throws: ReviewClientError.invalidCode) { try PairedTransport.check(
            refusal,
            operation: .pair,
        ) }
        #expect(throws: ReviewClientError.server(401)) {
            try PairedTransport.check(refusal, operation: .write)
        }
        #expect(throws: ReviewClientError.rejected) {
            try PairedTransport.check(
                response(401, build: ReviewBuild.id, revoked: true),
                operation: .write,
            )
        }
        #expect(throws: ReviewClientError.differentBuild("other")) {
            try PairedTransport.check(
                response(401, build: "other", revoked: true),
                operation: .read,
            )
        }
        #expect(throws: ReviewClientError.server(401)) {
            try PairedTransport.check(response(401, build: nil), operation: .read)
        }
        #expect(throws: ReviewClientError.server(403)) {
            try PairedTransport.check(response(403, build: ReviewBuild.id), operation: .write)
        }
        #expect(throws: ReviewClientError.differentBuild("other")) {
            try PairedTransport.check(response(426, build: "other"), operation: .pair)
        }
        #expect(throws: ReviewClientError.differentBuild("other")) {
            try PairedTransport.check(response(200, build: "other"), operation: .read)
        }
    }
}

extension ReviewSessionTests {
    @Test func returningARefusedSendKeepsItsTextAfterAnotherDeviceReplacedTheDraft() throws {
        let original = ReviewDraft(
            draftID: "draft",
            versionID: "first",
            parentVersionID: nil,
            payload: Data("original".utf8),
            destination: "thread",
        )
        let later = ReviewDraft(
            draftID: "draft",
            versionID: "later",
            parentVersionID: "first",
            payload: Data("edited".utf8),
            destination: "thread",
        )
        let mutation = DiscussionMutation(action: .post(
            anchor: .init(page: "p", blockID: "b", digest: "v"),
            body: "original",
            handler: .batch,
            draftID: "draft",
            versionID: "first",
        ))
        var queue = ReviewOutbox()
        try queue.enqueue(mutation, draft: original)
        queue.remote = [later]
        #expect(throws: ReviewClientError.changed) { try queue.returnToDrafts(mutation.id) }
        try queue.refuse(mutation, because: .conflict("Destination changed"))
        try queue.returnToDrafts(mutation.id)
        #expect(queue.sends.isEmpty)
        #expect(queue.drafts.contains(later))
        let restored = try #require(queue.drafts.first { $0.payload == original.payload })
        #expect(restored.versionID != original.versionID)
        #expect(restored.parentVersionID == original.versionID)
        #expect(restored.destination == original.destination)
    }
}

@Test func delayedBookmarkCannotReplaceAnotherWindowsNewerMove() {
    var moves = BookmarkMoves()
    let first = ProgressReview.plan(.init(reviewID: "plan", pageID: "one", section: "ten"))
    let second = ProgressReview.plan(.init(reviewID: "plan", pageID: "two", section: "hundred"))
    let separate = ProgressReview.plan(.init(reviewID: "other", pageID: "one"))
    let a = moves.reserve(first)
    let other = moves.reserve(separate)
    let b = moves.reserve(second)
    #expect(moves.current(b, for: second))
    #expect(!moves.current(a, for: first))
    #expect(moves.current(other, for: separate))
}
