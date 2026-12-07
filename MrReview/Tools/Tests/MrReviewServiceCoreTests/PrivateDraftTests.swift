import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Testing

private func id() -> String {
    UUID().uuidString.lowercased()
}

private func version(_ text: String, draft: String, parent: String? = nil) -> ReviewDraft {
    ReviewDraft(draftID: draft, versionID: id(), parentVersionID: parent, payload: Data(text.utf8))
}

@Test(arguments: [true, false])
func siblingsSurviveRetryRemovalAndOutOfOrderDelivery(parentFirst: Bool) throws {
    let root = version("original", draft: id())
    let phone = version("phone", draft: root.draftID, parent: root.versionID)
    let desktop = version("desktop", draft: root.draftID, parent: root.versionID)
    var drafts = PrivateDrafts()
    for item in parentFirst ? [root, phone, desktop] : [desktop, phone, root] {
        try drafts.apply(.save(item))
    }
    #expect(Set(drafts.drafts) == [phone, desktop])
    let before = drafts.fingerprint
    try drafts.apply(.save(root))
    #expect(drafts.fingerprint == before)
    let remove = ReviewDraftChange.remove(draftID: root.draftID, versionID: phone.versionID)
    try drafts.apply(remove)
    drafts = try JSONDecoder().decode(PrivateDrafts.self, from: JSONEncoder().encode(drafts))
    try drafts.apply(.save(phone))
    try drafts.apply(remove)
    #expect(drafts.drafts == [desktop])
    #expect(drafts.fingerprint != before)
}

@Test func removalBeforeSaveCannotResurrectOrEraseAnotherVersion() throws {
    let root = version("original", draft: id())
    var drafts = PrivateDrafts()
    try drafts.apply(.remove(draftID: root.draftID, versionID: root.versionID))
    try drafts.apply(.save(root))
    #expect(drafts.drafts.isEmpty && drafts.fingerprint == nil)
    for value in [
        ReviewDraft(
            draftID: id(),
            versionID: root.versionID,
            parentVersionID: nil,
            payload: root.payload,
        ),
        ReviewDraft(
            draftID: root.draftID,
            versionID: root.versionID,
            parentVersionID: nil,
            payload: Data([0]),
        ),
        ReviewDraft(
            draftID: root.draftID,
            versionID: root.versionID,
            parentVersionID: id(),
            payload: root.payload,
        ),
    ] {
        #expect(throws: DiscussionError.self) { try drafts.apply(.save(value)) }
    }
    #expect(throws: DiscussionError.self) {
        try drafts.apply(.remove(draftID: id(), versionID: root.versionID))
    }
}

@Test func invalidDraftAncestryLeavesExistingCopiesIntact() throws {
    let parent = id()
    let child = version("first online", draft: id(), parent: parent)
    var drafts = PrivateDrafts()
    try drafts.apply(.save(child))
    let expected = drafts
    for bad in [
        ReviewDraft(
            draftID: child.draftID,
            versionID: parent,
            parentVersionID: child.versionID,
            payload: Data(),
        ),
        ReviewDraft(draftID: id(), versionID: parent, parentVersionID: nil, payload: Data()),
        ReviewDraft(
            draftID: child.draftID,
            versionID: id(),
            parentVersionID: "../escape",
            payload: Data(),
        ),
        ReviewDraft(
            draftID: child.draftID,
            versionID: id(),
            parentVersionID: child.versionID,
            payload: Data(repeating: 0, count: 1024 * 1024 + 1),
        ),
    ] {
        #expect(throws: DiscussionError.self) { try drafts.apply(.save(bad)) }
        #expect(drafts == expected)
    }
}

@Test func onlyAuthorizedWritersObservePrivateDraftActivity() throws {
    let summary = ReviewSummary(id: "plan", title: "Example", series: "series", digest: "content")
    var reader = DeviceGrant(id: "read", tokenHash: "hash", reviewID: summary.id)
    var writer = DeviceGrant(id: "write", tokenHash: "hash", reviewID: summary.id, canWrite: true)
    var other = DeviceGrant(id: "other", tokenHash: "hash", reviewID: "different", canWrite: true)
    reader.observe([summary])
    writer.observe([summary])
    other.observe([summary])
    let originalReader = reader
    let originalOther = other
    let cursor = writer.history.last?.cursor
    var drafts = PrivateDrafts()
    try drafts.apply(.save(version("private", draft: id())))
    let saved = [summary.id: drafts]
    reader.observe([summary], drafts: saved)
    writer.observe([summary], drafts: saved)
    other.observe([summary], drafts: saved)
    #expect(reader == originalReader)
    #expect(other == originalOther)
    let changed = try #require(writer.changes(since: cursor).reviews.first)
    #expect(changed.canWrite && changed.draftsDigest == drafts.fingerprint)
}
