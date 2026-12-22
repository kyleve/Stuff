import Foundation
import MrReviewAPI

func discussionJSON(_ value: some Encodable) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(value)
}

extension GuidanceScope {
    fileprivate var label: String {
        switch self {
            case .series: "Whole plan"
            case let .page(path): path
            case .target: "Selected passage"
        }
    }
}

extension DiscussionAction {
    fileprivate var heading: String {
        switch self {
            case let .post(_, _, handler, _, _, _, _): handler == .batch ? "Added to batch" : "Asked now"
            case .reply: "Answered"
            case let .transfer(_, _, _, _, handler): "Transferred to \(handler.rawValue)"
            case .cancel: "Cancelled request"
            case .startEdit: "Started editing"
            case .reconcile: "Reviewed interrupted edits"
            case .resolve: "Resolved"
            case .reopen: "Reopened"
            case .reattach: "Reattached"
            case let .guide(_, _, kind, scope, _, _, _, _, _): "\(kind.rawValue.capitalized) · \(scope.label)"
            case .adopt: "Adopted proposal"
            case .decline: "Declined proposal"
            case .withdraw: "Withdrew guidance"
            case .queueEdit: "Requested an edit"
            case .evidence: "Added evidence"
        }
    }
}

/// The canonical JSON retains byte-exact input, including CRLF and trailing newlines.
/// Rebuilding the complete Markdown verifies the readable rendering, every frame
/// boundary and the checksum of the final event, which has no successor yet.
struct DiscussionFile {
    private struct Entry: Codable {
        let format: Int
        let series: String
        let recordID: String
        let previous: String?
        let handler: DiscussionHandler
        let textBytes: Int
        let event: DiscussionEvent
    }

    let series: String
    private(set) var record: DiscussionRecord
    private(set) var bytes: Data
    private(set) var handlers: [String: DiscussionHandler] = [:]
    private var previous: String?
    private var eventBytes = 0
    private var guidanceBytes = 0
    private var maxAnchorBytes = 0
    private var requestCount = 0

    /// Charge escaped wire bytes for every event. Effective and proposed notes
    /// can repeat distinct guidance events. Both the original anchor and a
    /// placement may repeat the largest anchor. Reserve 1 KiB for the envelope,
    /// IDs and changed offsets, and 256 bytes per possible pending request.
    /// Doubling notes covers any historical prefix beside the current state.
    var responseBudget: Int {
        let projection = 1024 + eventBytes + guidanceBytes + 2 * maxAnchorBytes + 256 * requestCount
        return record.isNote ? 2 * projection : projection
    }

    init(series: String, id: String, isNote: Bool) {
        self.series = series
        record = DiscussionRecord(id: id, isNote: isNote)
        bytes = Data("# \(isNote ? "Guidance" : "Discussion") \(id)\n".utf8)
    }

    init(series: String, id: String, isNote: Bool, bytes: Data) throws {
        self.init(series: series, id: id, isNote: isNote)
        guard RevisionEntry.validID(id), bytes.count <= SeriesMap.maxFile else {
            throw DiscussionError.damaged("Invalid file name or size.")
        }
        for line in bytes.split(separator: 10) where line.first == 123 {
            let entry = try JSONDecoder().decode(Entry.self, from: line)
            try append(entry.event, handler: entry.handler)
            guard self.bytes.count <= bytes.count
            else { throw DiscussionError.damaged("Truncated event.") }
        }
        guard !record.events.isEmpty, self.bytes == bytes else {
            throw DiscussionError.damaged("The event chain, checksums or readable text changed.")
        }
    }

    mutating func append(_ event: DiscussionEvent, handler: DiscussionHandler) throws {
        let date = try Date(event.timestamp, strategy: .iso8601)
        guard handlers[event.id] == nil,
              date.ISO8601Format() == event.timestamp
        else {
            throw DiscussionError.invalid("Duplicate event ID or invalid timestamp.")
        }
        try record.append(event, handler: handler)
        let encoder = JSONEncoder()
        let size = try encoder.encode(event).count + 1
        eventBytes += size
        if case .guide = event.action {
            guidanceBytes += size
        }
        if let anchor = event.context?.anchor {
            maxAnchorBytes = try max(
                maxAnchorBytes,
                encoder.encode(anchor).count,
            )
        }
        switch event.action {
            case .post, .queueEdit: requestCount += 1
            default: break
        }
        handlers[event.id] = handler
        let action = event.action
        let entry = Entry(
            format: 1,
            series: series,
            recordID: record.id,
            previous: previous,
            handler: handler,
            textBytes: action.text?.utf8.count ?? 0,
            event: event,
        )
        var frame = "\n## \(action.heading)\n\n\(event.timestamp) · \(event.actor.isOwner ? "Owner" : "Agent") \(event.actor.name) · \(event.id)\n"
        if let viewed = event.viewed {
            guard viewed.digest.utf8.count == 64,
                  viewed.digest.allSatisfy({ $0.isASCII && $0.isHexDigit }),
                  viewed.revision.map(RevisionEntry.validID) != false
            else {
                throw DiscussionError.invalid("Invalid message source version.")
            }
            frame += "\nRead \(viewed.revision ?? "live draft") · \(viewed.digest)\n"
        }
        if let follows = event.follows {
            frame += "\nFollow-up to \(follows).\n"
        }
        if let context = event.context {
            let target = context.anchor
            let mode = target.spans.isEmpty ? "Whole block" : "Exact selection"
            frame += "\n\(mode) in \(target.page) at \(target.revision ?? target.digest)\n"
            frame += quote(target.quote ?? context.caption ?? context.excerpt)
        }
        if case let .guide(_, _, _, _, source, promoted, _, _, reason) = action {
            if let source {
                frame += "\nSource\n" + quote(source)
            }
            if let promoted {
                frame += "\nPromoted from message \(promoted).\n"
            }
            if let reason {
                frame += "\nReason\n" + quote(reason)
            }
        }
        switch action {
            case let .reply(_, request, _, _, _), let .transfer(_, request, _, _, _),
                 let .startEdit(_, request, _), let .cancel(_, _, request):
                frame += "\nFor request \(request).\n"
            case let .withdraw(_, _, _, replacement?):
                frame += "\nReplaced by [\(replacement)](\(replacement).md).\n"
            default: break
        }
        if let text = action.text {
            frame += quote(text)
        }
        try frame += "\n```json\n" + String(decoding: discussionJSON(
            entry,
        ), as: UTF8.self) + "\n```\n"
        let digest = Identity.digest(Data(frame.utf8))
        frame += "<!-- SHA-256 \(digest) -->\n"
        bytes.append(contentsOf: frame.utf8)
        previous = digest
        guard bytes.count <= SeriesMap.maxFile
        else { throw DiscussionError.invalid("Discussion file exceeds 16 MiB.") }
    }

    private func quote(_ text: String) -> String {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n").components(separatedBy: "\n")
        return "\n" + lines.map { "> " + $0 }.joined(separator: "\n") + "\n"
    }
}
