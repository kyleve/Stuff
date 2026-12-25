import Foundation
import MrReviewAPI
@testable import MrReviewCore
import Testing

struct ReviewOutboxTests {
    /// Frozen format 3 bytes. A different device posted the same shared draft
    /// first, so the stored receipt's event and local operation differ.
    private let stored = Data("""
    {
      "sequence":8,"remote":[],"changes":[],
      "sends":[{"mutation":{"id":"second","action":{"resolve":{"threadID":"t","expected":"old"}}}}],
      "problems":{"second":"Reopened"},
      "receipts":{"z":{"recordID":"t","eventID":"other-device","replayed":true},
                  "a":{"recordID":"t","eventID":"a","replayed":false}},
      "acknowledged":["z","a"]
    }
    """.utf8)

    @Test func formatThreePreservesRefusalAndReceiptOrderAcrossRetry() throws {
        var queue = try JSONDecoder().decode(ReviewOutbox.self, from: stored)
        let send = try #require(queue.sends.first)
        #expect(send.refusal == "Reopened")
        #expect(queue.readyToSend.isEmpty)
        #expect(queue.receipt(for: "z")?.eventID == "other-device")
        #expect(queue.recentReceipts.map(\.operationID) == ["a", "z"])
        try queue.retry(send.mutation.id)
        #expect(queue.readyToSend == [send.mutation])
        #expect(throws: ReviewClientError.changed) { try queue.returnToDrafts(send.mutation.id) }
        let receipt = DiscussionReceipt(recordID: "t", eventID: "second")
        try queue.delivered(send.mutation, receipt: receipt)
        #expect(queue.readyToSend.isEmpty)
        #expect(throws: ReviewClientError.changed) {
            try queue.refuse(send.mutation, because: .invalid("Late reply"))
        }

        let bytes = try JSONEncoder().encode(queue)
        let fields = try #require(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        #expect(fields["acknowledged"] as? [String] == ["z", "a", "second"])
        #expect((fields["problems"] as? [String: String])?.isEmpty == true)
        #expect((fields["sends"] as? [Any])?.isEmpty == true)
        let saved = try JSONDecoder().decode(ReviewOutbox.self, from: bytes)
        #expect(saved.receipt(for: "second") == receipt)
    }

    @Test func contradictoryStorageCannotAuthorizeASecondSend() throws {
        let conflict = String(decoding: stored, as: UTF8.self)
            .replacingOccurrences(of: "second", with: "z")
        #expect(throws: ReviewClientError.storageFormat) {
            try JSONDecoder().decode(ReviewOutbox.self, from: Data(conflict.utf8))
        }
    }

    @Test func withdrawalDoesNotAdmitARefusedSendToAnExistingPass() throws {
        var box = ReviewOutbox()
        let first = DiscussionMutation(action: .resolve(threadID: "a", expected: "current"))
        let second = DiscussionMutation(action: .resolve(threadID: "b", expected: "old"))
        try box.enqueue(first, draft: nil)
        try box.enqueue(second, draft: nil)
        try box.refuse(second, because: .conflict("Changed"))
        let pass = box.readyToSend
        try box.returnToDrafts(second.id)
        #expect(pass == [first])
        #expect(throws: ReviewClientError.changed) { try box.retry(second.id) }
        #expect(throws: ReviewClientError.changed) {
            try box.delivered(second, receipt: DiscussionReceipt(recordID: "b", eventID: second.id))
        }
        #expect(box.sends.map(\.mutation) == [first])
    }
}
