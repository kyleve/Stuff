import Foundation
import MrReviewAPI

/// Keep a receipt for every saved version. If an offline edit arrives after
/// submission, its parent can be gone while the new text still belongs here.
struct CodeJournal: Codable, Equatable, Sendable {
    var saved = [UUID: String]()
    var drafts = [UUID: CodeDraft]()
    var replaced = Set<UUID>()
    var questions = [CodeExchange]()
    var feedback: CodeFeedback?
    var issue: String?
    var submissions = [CodeSubmission]()
    var actions = [CodeThreadAction]()
    var previews = [CodePreview]()

    func held(_ version: UUID) -> Bool {
        submissions
            .contains { $0.holdsDrafts && $0.preview.drafts.contains { $0.version == version } }
    }

    mutating func save(_ value: CodeDraft) throws {
        guard value.body.utf8.count <= 60000, value.anchor.quote.utf8.count <= 16384,
              value.parent != value.version else { throw Access.invalid }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let hash = try digest(encoder.encode(value))
        if let previous = saved[value.version] {
            guard previous == hash else { throw Access.stale }
            return
        }
        if let parent = value.parent {
            if let original = drafts[parent] {
                guard original.id == value.id, original.threadID == value.threadID,
                      original.anchor == value.anchor,
                      !original.includesAgentText || value.includesAgentText
                else { throw Access.stale }
            }
            // A version already in a submission must remain available for recovery.
            if !held(parent) {
                drafts.removeValue(forKey: parent)
            }
            replaced.insert(parent)
        }
        saved[value.version] = hash
        if !replaced.contains(value.version) {
            drafts[value.version] = value
        }
    }

    mutating func discard(_ version: UUID) throws {
        guard !held(version), saved[version] != nil else { throw Access.stale }
        drafts.removeValue(forKey: version)
        replaced.insert(version)
    }

    func selected(_ versions: [UUID]) throws -> [CodeDraft] {
        guard !versions.isEmpty, versions.count <= 50,
              Set(versions).count == versions.count else { throw Access.invalid }
        return try versions.map { version in
            guard let draft = drafts[version], !held(version) else { throw Access.stale }
            return draft
        }
    }
}
