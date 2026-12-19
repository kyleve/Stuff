import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct InboxHeading: View {
    let item: InboxRow
    let symbol: SFSymbol
    let selected: Bool
    let open: () -> Void
    @Environment(\.reviewIndex) private var index

    var body: some View {
        let identity = LibraryIdentity(item.target)
        let listed = index[identity]
        // The device bookmark may pin an older version. Keep its device and
        // PR number visible without attributing today's changes to that pin.
        let saved = if case .bookmark = item.target {
            true
        } else {
            false
        }
        let info = saved ? nil : listed
        let isPull = if case .pull = identity {
            true
        } else {
            false
        }
        let title = isPull ? listed?.original ?? item.title : item.title
        let source = if saved, isPull, let listed {
            "\(listed.source) · \(item.source)"
        } else {
            item.source
        }
        ReviewListRow(
            info: info,
            title: title,
            source: source,
            symbol: symbol,
            selected: selected,
            open: open,
            subject: isPull ? listed?.subject ?? ReviewSubject(title) : nil,
            status: status(pull: isPull, showsDraft: info?.draft == true),
            stale: item.stale,
        )
    }

    private func status(pull: Bool, showsDraft: Bool) -> String {
        var reason = item.reason
        if showsDraft, reason.hasPrefix("Draft · ") {
            reason.removeFirst("Draft · ".count)
        }
        var parts = [String]()
        if !["Files remaining", "Plan pages remaining", "New pull request"].contains(reason)
            || item.remaining == nil
        {
            parts.append(reason)
        }
        if let remaining = item.remaining {
            let unit = pull ? "file" : "page"
            parts.append("\(remaining) \(unit)\(remaining == 1 ? "" : "s") left")
        }
        if let due = item.due {
            parts.append("Reminder · \(due.formatted())")
        }
        if case let .bookmark(bookmark) = item.target {
            switch bookmark.location {
                case let .pull(pin):
                    if let line = pin.lines?.lowerBound {
                        parts.append("Line \(line)")
                    }
                case let .plan(pin):
                    if let section = pin.section {
                        parts.append(section)
                    }
            }
            parts.append(bookmark.saved.formatted(.relative(presentation: .named)))
        }
        return parts.joined(separator: " · ")
    }
}
