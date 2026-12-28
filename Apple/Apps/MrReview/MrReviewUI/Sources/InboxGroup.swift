import Foundation
import MrReviewAPI

/// Only the sidebar combines reasons. Each child keeps its exact navigation
/// target and versioned reminder, including a saved position on another device.
struct InboxEntry: Identifiable {
    enum ID: Hashable {
        case reason(String)
        case pull(PullID, UUID)

        init(_ row: InboxRow) {
            switch row.target {
                case let .pull(id, registration): self = .pull(id, registration)
                case let .code(code): self = .pull(code.id, code.registration)
                case let .bookmark(bookmark):
                    if case let .pull(pin) = bookmark.location {
                        self = .pull(pin.id, pin.registration)
                    } else {
                        self = .reason(row.id)
                    }
                case .plan, .passage, .batch, .draft: self = .reason(row.id)
            }
        }
    }

    let id: ID
    let first: InboxRow
    let reasons: [InboxRow]

    var target: InboxTarget {
        // A single Continue reviewing row is already an explicit device
        // bookmark. Keep its pinned location one tap away.
        if reasons.count == 1, case .bookmark = first.target {
            return first.target
        }
        if case let .pull(id, registration) = self.id {
            return .pull(id, registration: registration)
        }
        return first.target
    }

    var needsDisclosure: Bool {
        reasons.count > 1 || first.target != target
    }

    var source: String {
        if case let .pull(id, _) = self.id {
            return "\(id.repository) #\(id.number)"
        }
        return first.source
    }

    var title: String {
        // Prefer the listing over a local draft path or a device bookmark.
        if let listing = reasons.first(where: { $0.target == target }) {
            return listing.title
        }
        if let shared = reasons.first(where: { $0.source == source }) {
            return shared.title
        }
        let prefix = source + " · "
        return first.title.hasPrefix(prefix) ? String(first.title.dropFirst(prefix.count)) : first
            .title
    }

    var summary: String {
        var threads = 0, drafts = 0, snoozed = 0, bookmarks = 0
        var other: [String] = []
        var review: String?
        for row in reasons {
            if row.section == .snoozed {
                snoozed += 1
                continue
            }
            switch row.target {
                case .pull:
                    if let count = row.remaining {
                        let files = count == 1 ? "1 file left" : "\(count) files left"
                        review = row.reason.hasPrefix("Draft · ") ? "Draft PR · " + files : files
                    } else {
                        review = row.reason
                    }
                case let .code(code):
                    if code.draft != nil {
                        drafts += 1
                    } else if code.threadID != nil, code.action == nil {
                        threads += 1
                    } else {
                        other.append(row.reason)
                    }
                case .bookmark: bookmarks += 1
                case .plan, .passage, .batch, .draft: break
            }
        }
        var parts: [String] = []
        if threads > 0 {
            parts.append(threads == 1 ? "1 open thread" : "\(threads) open threads")
        }
        if drafts > 0 {
            parts.append(drafts == 1 ? "1 draft" : "\(drafts) drafts")
        }
        if let first = other.first {
            parts.append(other.count == 1 ? first : "\(other.count) actions")
        }
        if let review {
            parts.append(review)
        }
        if snoozed > 0 {
            parts.append("\(snoozed) snoozed")
        }
        if bookmarks > 0, parts.isEmpty {
            parts.append("Continue reviewing")
        }
        return parts.joined(separator: " · ")
    }

    func matches(_ query: String) -> Bool {
        query.isEmpty || [source, title, summary].joined(separator: " ")
            .localizedCaseInsensitiveContains(query) ||
            reasons.contains {
                [$0.title, $0.source, $0.reason, $0.detail.title].joined(separator: " ")
                    .localizedCaseInsensitiveContains(query)
            }
    }
}

extension InboxRow {
    struct Detail {
        let title: String
        let subtitle: String?
        var needsNumber = false
    }

    var detail: Detail {
        switch target {
            case let .code(code):
                if let anchor = code.anchor {
                    return Detail(title: anchor.label, subtitle: reason)
                }
                // Older mini builds and offline copies have only the reason.
                // These labels never determine where a tap or reminder goes.
                if code.threadID != nil, let separator = reason.range(of: " · ") {
                    let status = String(reason[..<separator.lowerBound])
                    let location = reason[separator.upperBound...]
                    let split = location.range(of: " · ")
                    let title = String(location[..<(split?.lowerBound ?? location.endIndex)])
                    let message = split.map { String(location[$0.upperBound...]) }
                    let note = status == "Decision open on a GitHub thread" ? nil : status
                    let subtitle = [note, message].compactMap(\.self).joined(separator: " · ")
                    return Detail(title: title, subtitle: subtitle.isEmpty ? nil : subtitle)
                }
                return Detail(title: reason, subtitle: nil, needsNumber: code.threadID != nil)
            case let .bookmark(bookmark): return Detail(
                    title: bookmark.deviceName,
                    subtitle: reason,
                )
            case .pull: return Detail(
                    title: reason == "Files remaining" ? "Review files" : reason,
                    subtitle: nil,
                )
            case .plan, .passage, .batch, .draft: return Detail(title: title, subtitle: reason)
        }
    }
}

struct InboxGroup: Identifiable {
    enum ID: Hashable {
        case stack(UUID, String)
        case entry(InboxEntry.ID)
    }

    let id: ID
    var entries: [InboxEntry]

    struct Sections {
        let newReviews: [InboxEntry]
        let groups: [InboxSection: [InboxGroup]]
        let hasRowsBeforeSearch: Bool

        var isEmpty: Bool {
            newReviews.isEmpty && groups.isEmpty
        }
    }

    static func sections(
        _ rows: [InboxRow],
        query: String,
        index: ReviewListIndex? = nil,
        hasOpened: (PullID, UUID) -> Bool = { _, _ in false },
    ) -> Sections {
        var newRows: [(row: InboxRow, created: Date)] = []
        var bySection: [InboxSection: [InboxRow]] = [:]
        for row in rows {
            if let created = row.newReviewCreatedAt, case let .pull(id, registration) = row.target,
               row.section == .ready || row.section == .activity, !hasOpened(id, registration)
            {
                newRows.append((row, created))
            } else if row.section != .activity {
                // A hydrated PR is still ready after opening. A catalog-only shortcut
                // disappears until the mini has discussion or file data for it.
                bySection[row.section, default: []].append(row)
            }
        }
        newRows.sort {
            if $0.created != $1.created {
                return $0.created > $1.created
            }
            return ($0.row.source, $0.row.id) < ($1.row.source, $1.row.id)
        }
        // A snoozed thread must not bury an active draft on the same PR.
        let priority: [InboxSection] = [.owner, .ready, .agent, .saved, .snoozed, .resume]
        let ordered = newRows.map(\.row) + priority.flatMap { bySection[$0] ?? [] }
        var reasons = Dictionary(grouping: ordered, by: InboxEntry.ID.init)
        // Pick a PR's section before applying search so matches keep their other reasons.
        func takeEntry(_ row: InboxRow) -> InboxEntry? {
            let id = InboxEntry.ID(row)
            guard let items = reasons.removeValue(forKey: id) else { return nil }
            let entry = InboxEntry(id: id, first: row, reasons: items)
            return entry.matches(query) || index?[LibraryIdentity(entry.target)]?
                .matches(query) == true
                ? entry : nil
        }

        let newReviews = newRows.compactMap { takeEntry($0.row) }
        var result: [InboxSection: [Self]] = [:]
        for section in priority {
            var groups: [Self] = []
            var indices: [ID: Int] = [:]
            for row in bySection[section] ?? [] {
                guard let entry = takeEntry(row) else { continue }
                let id = entry.id
                let key: ID = if section == .ready, let stack = row.stackID, case let .pull(
                    _,
                    registration,
                ) = id {
                    .stack(registration, stack)
                } else {
                    .entry(id)
                }
                if let index = indices[key] {
                    groups[index].entries.append(entry)
                } else {
                    indices[key] = groups.count
                    groups.append(Self(id: key, entries: [entry]))
                }
            }
            for i in groups.indices where groups[i].entries.count > 1 {
                groups[i].entries
                    .sort { ($0.first.stackPosition ?? .max) < ($1.first.stackPosition ?? .max) }
            }
            if !groups.isEmpty {
                result[section] = groups
            }
        }
        return Sections(
            newReviews: newReviews,
            groups: result,
            hasRowsBeforeSearch: !ordered.isEmpty,
        )
    }
}
