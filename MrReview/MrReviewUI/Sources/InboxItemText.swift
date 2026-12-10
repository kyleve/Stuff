import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct InboxItemText: View {
    let item: InboxRow
    let selected: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.sidebar.spacing) {
            Text(verbatim: item.title).font(.body.weight(.medium))
                .lineLimit(style.sidebar.titleLines)
            Group {
                Text(verbatim: item.source).truncationMode(.middle)
                Text(verbatim: item.reason)
                if let remaining = item.remaining {
                    Text("\(remaining) remaining")
                }
                if let due = item.due {
                    Text("Reminder · \(due.formatted())")
                }
                if case let .bookmark(bookmark) = item.target {
                    switch bookmark.location {
                        case let .pull(pin):
                            if let line = pin.lines?.lowerBound {
                                Text("Line \(line)")
                            }
                        case let .plan(pin):
                            if let section = pin.section {
                                Text(verbatim: section)
                            }
                    }
                    Text(bookmark.saved, style: .relative)
                }
            }
            .font(.caption)
            .foregroundStyle(selected ? style.sidebar.selectedText : Color.secondary)
            .lineLimit(style.sidebar.detailLines)
            if item.stale {
                Label("Last known state", systemSymbol: .exclamationmarkTriangle).font(.caption)
            }
        }
    }
}
