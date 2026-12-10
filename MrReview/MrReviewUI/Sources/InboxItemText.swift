import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct InboxItemText: View {
    let item: InboxRow
    let selected: Bool
    let detailNumber: Int?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.sidebar.spacing) {
            if let detailNumber {
                let detail = item.detail
                Text(verbatim: (detail.needsNumber ? "\(detailNumber). " : "") + detail.title)
                    .font(ReviewFont.callout)
                    .truncationMode(.middle)
            } else {
                Text(verbatim: item.title).font(ReviewFont.body.weight(.medium))
                    .lineLimit(style.sidebar.titleLines)
            }
            Group {
                if detailNumber == nil {
                    Text(verbatim: item.source).truncationMode(.middle)
                    Text(verbatim: item.reason)
                } else if let subtitle = item.detail.subtitle {
                    Text(verbatim: subtitle)
                }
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
            .font(ReviewFont.caption)
            .foregroundStyle(selected ? style.sidebar.selectedText : Color.secondary)
            .lineLimit(style.sidebar.detailLines)
            if item.stale {
                Label("Last known state", systemSymbol: .exclamationmarkTriangle)
                    .font(ReviewFont.caption)
            }
        }
    }
}
