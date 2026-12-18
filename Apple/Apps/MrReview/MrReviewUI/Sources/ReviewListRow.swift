import MrReviewAPI
import SFSafeSymbols
import SwiftUI

extension EnvironmentValues {
    @Entry var reviewIndex = ReviewListIndex(listings: [], plans: [])
}

/// The main action fills the row. The count, focus and stack each have their
/// own button, so inspecting a count cannot change the reader's selection.
struct ReviewListRow: View {
    let info: ReviewListInfo?
    let title: String
    let source: String
    let symbol: SFSymbol
    let selected: Bool
    let open: () -> Void
    var subject: ReviewSubject?
    var status: String?
    var stale = false
    @Environment(\.reviewStyle) private var style

    private var summary: String {
        [
            title,
            source,
            info?.draft == true ? "Draft" : nil,
            status,
            stale ? "Last known state" : nil,
        ]
        .compactMap(\.self).joined(separator: ", ")
    }

    var body: some View {
        ReviewListLabel(row: self)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: style.mark.actionSize)
            .background {
                Button(action: open) {
                    Color.clear.contentShape(Rectangle())
                }
                .accessibilityLabel(Text(verbatim: summary))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .help(summary)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)
    }
}

private struct ReviewListLabel: View {
    let row: ReviewListRow
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.sidebar.gap) {
            ReviewListText(row: row)
            ReviewByline(row: row)
            if let info = row.info, info.stackLabel != nil || info.focusLabel != nil {
                ReviewIndicators(info: info)
            }
            if let status = row.status, !status.isEmpty {
                Text(verbatim: status).font(ReviewFont.subheadline)
                    .foregroundStyle(style.sidebar.metadata)
                    .lineLimit(style.sidebar.detailLines)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
            if row.stale {
                Label("Last known state", systemSymbol: .exclamationmarkTriangle)
                    .font(ReviewFont.caption).allowsHitTesting(false).accessibilityHidden(true)
            }
        }
    }
}

private struct ReviewListText: View {
    let row: ReviewListRow
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Text(verbatim: row.subject?.title ?? row.title)
            .font(style.sidebar.subject)
            .lineLimit(style.sidebar.titleLines)
            .frame(maxWidth: .infinity, alignment: .leading)
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}
