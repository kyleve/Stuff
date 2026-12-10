import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct InboxPullItem: View {
    let entry: InboxEntry
    @Binding var expanded: Set<InboxEntry.ID>
    let open: () -> Void
    @Environment(\.libraryNavigation) private var navigation
    @Environment(\.reviewStyle) private var style

    private var selected: Bool {
        navigation?.inboxRowID == entry.id && navigation?.path.isEmpty == true
    }

    private var showing: Bool {
        expanded.contains(entry.id)
    }

    var body: some View {
        HStack {
            Button(action: open) {
                InboxPullLabel(entry: entry, selected: selected)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(selected ? .isSelected : [])
            }
            .help([entry.title, entry.source, entry.summary].joined(separator: "\n"))
            Button {
                if showing {
                    expanded.remove(entry.id)
                } else {
                    expanded.insert(entry.id)
                }
            } label: {
                Image(systemSymbol: showing ? .chevronDown : .chevronForward)
                    .font(ReviewFont.caption.weight(.semibold))
                    .frame(minWidth: style.mark.actionSize, minHeight: style.mark.actionSize)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("\(showing ? "Hide" : "Show") details for \(entry.source)")
            .help(showing ? "Hide details" : "Show discussions, saved work and reminders")
        }
        .buttonStyle(.plain)
        .foregroundStyle(selected ? style.sidebar.selectedText : Color.primary)
        .listRowBackground(SidebarHighlight(selected: selected))
    }
}

private struct InboxPullLabel: View {
    let entry: InboxEntry
    let selected: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: style.sidebar.spacing) {
                Text(verbatim: entry.title).font(ReviewFont.body.weight(.medium))
                    .lineLimit(style.sidebar.titleLines)
                Group {
                    Text(verbatim: entry.source).truncationMode(.middle)
                    Text(verbatim: entry.summary)
                }
                .font(ReviewFont.caption)
                .foregroundStyle(selected ? style.sidebar.selectedText : Color.secondary)
                .lineLimit(style.sidebar.detailLines)
                if entry.reasons.contains(where: \.stale) {
                    Label("Last known state", systemSymbol: .exclamationmarkTriangle)
                        .font(ReviewFont.caption)
                }
            }
        } icon: {
            Image(systemSymbol: .arrowTriangleBranch)
        }
    }
}
