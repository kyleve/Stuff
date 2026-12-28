import Foundation
import MrReviewAPI
import SwiftData

/// A confirmed reset survives an interrupted handshake and a crash between
/// saving the replacement snapshot and advancing Keychain.
@Model
final class RetiredDevice {
    var scope: String
    init(scope: String) {
        self.scope = scope
    }
}

extension CodeDraft {
    fileprivate var recoveryText: String {
        let pull = anchor.target.id
        var lines = ["\(pull.repository) #\(pull.number)", anchor.path, "Commit \(anchor.commit)"]
        if let side = anchor.side, let range = anchor.lines {
            lines
                .append(
                    "\(side == .old ? "Before" : "After") lines \(range.lowerBound)–\(range.upperBound)",
                )
        }
        if let threadID {
            lines.append("Reply to \(threadID)")
        }
        // The commit and coordinates locate the source without retaining its contents.
        return (lines + [publicationBody]).joined(separator: "\n")
    }
}

/// A replacement keeps only the author's text. Never move a queued operation,
/// an acknowledgement or a cached authorization into the replacement store.
enum ReviewRecovery {
    static func copies(
        in context: ModelContext,
        pairing: ReviewPairing,
    ) throws -> [UUID: String] {
        // Keychain can fail after the SwiftData commit. On retry, include text
        // already rescued for this grant, even if the service reset again.
        let prefix = pairing.trustScope + "/"
        var copies = [UUID: String]()
        for row in try context.fetch(FetchDescriptor<RecoveredProse>())
            where row.scope.hasPrefix(prefix)
        {
            copies[row.id] = row.text
        }
        for row in try context.fetch(FetchDescriptor<PrivateQueue>())
            where row.scope.hasPrefix(prefix)
        {
            let box = try JSONDecoder().decode(ReviewOutbox.self, from: row.bytes)
            for text in box.recoverable(includeDestination: true) {
                copies[UUID()] = "Plan \(row.reviewID)\n\(text)"
            }
        }
        for row in try context.fetch(FetchDescriptor<PendingCodeText>())
            where row.scope.hasPrefix(prefix)
        {
            let draft = try JSONDecoder().decode(CodeDraft.self, from: row.bytes)
            copies[UUID()] = draft.recoveryText
        }
        return copies
    }

    static func replace(
        in context: ModelContext,
        pairing: ReviewPairing,
        snapshot: Library?,
        retiring scope: String? = nil,
    ) throws -> [UUID: String] {
        let copies = try copies(in: context, pairing: pairing)
        do {
            try erase(in: context)
            if let scope {
                context.insert(RetiredDevice(scope: scope))
            }
            for (id, text) in copies {
                let copy = RecoveredProse(scope: pairing.scope, text: text)
                copy.id = id
                context.insert(copy)
            }
            if let snapshot {
                guard let cursor = snapshot.cursor, let checked = snapshot.checked else {
                    throw ReviewClientError.invalidResponse
                }
                try context.insert(LibraryCheckpoint(
                    scope: pairing.scope,
                    cursor: cursor,
                    checked: checked,
                    summaries: JSONEncoder().encode(snapshot.reviews),
                ))
            }
            try context.save()
            return copies
        } catch {
            context.rollback()
            throw error
        }
    }

    static func erase(in context: ModelContext) throws {
        // Use ordinary deletes so replacement text and the new checkpoint
        // commit together, including when deleting external payloads.
        for model in ReviewStorage.modelTypes {
            try erase(model, in: context)
        }
    }

    private static func erase<Model: PersistentModel>(
        _: Model.Type,
        in context: ModelContext,
    ) throws {
        for row in try context.fetch(FetchDescriptor<Model>()) {
            context.delete(row)
        }
    }
}
