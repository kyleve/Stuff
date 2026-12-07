import Foundation
import MrReviewAPI
@testable import MrReviewCore
import Testing

struct ReviewSessionTests {
    @Test func pairingRejectsNonLoopbackAndEmbeddedCredentials() throws {
        for endpoint in [
            "https://other.example:8787",
            "http://127.0.0.1:8787",
            "https://test@127.0.0.1:8787",
        ] {
            let value = try ReviewPairing(
                endpoint: #require(URL(string: endpoint)),
                fingerprint: String(repeating: "a", count: 64),
                token: String(repeating: "b", count: 64),
            )
            let text = try String(decoding: JSONEncoder().encode(value), as: UTF8.self)
            #expect(throws: ReviewClientError.invalidPairing) { try ReviewPairing.parse(text) }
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
        queue.problems[mutation.id] = "Destination changed"
        try queue.returnToDrafts(mutation.id)
        #expect(queue.pending.isEmpty)
        #expect(queue.drafts.contains(later))
        let restored = try #require(queue.drafts.first { $0.payload == original.payload })
        #expect(restored.versionID != original.versionID)
        #expect(restored.parentVersionID == original.versionID)
        #expect(restored.destination == original.destination)
    }
}
