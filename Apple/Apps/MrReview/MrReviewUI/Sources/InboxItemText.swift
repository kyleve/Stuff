import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct InboxItemText: View {
    let item: InboxRow
    let detailNumber: Int
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.sidebar.spacing) {
            let detail = item.detail
            Text(verbatim: (detail.needsNumber ? "\(detailNumber). " : "") + detail.title)
                .font(ReviewFont.callout)
                .truncationMode(.middle)
            Group {
                if let subtitle = detail.subtitle {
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
            .foregroundStyle(style.sidebar.metadata)
            .lineLimit(style.sidebar.detailLines)
            if item.stale {
                Label("Last known state", systemSymbol: .exclamationmarkTriangle)
                    .font(ReviewFont.caption)
            }
        }
    }
}
