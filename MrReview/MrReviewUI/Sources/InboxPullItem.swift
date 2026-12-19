import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct InboxPullItem: View {
    let entry: InboxEntry
    @Binding var expanded: Set<InboxEntry.ID>
    let open: () -> Void
    @Environment(\.libraryNavigation) private var navigation
    @Environment(\.reviewIndex) private var index
    @Environment(\.reviewStyle) private var style

    private var selected: Bool {
        navigation?.inboxRowID == entry.id && navigation?.path.isEmpty == true
    }

    private var showing: Bool {
        expanded.contains(entry.id)
    }

    var body: some View {
        HStack(spacing: 0) {
            let info = index[LibraryIdentity(entry.target)]
            let title = info?.original ?? entry.title
            ReviewListRow(
                info: info,
                title: title,
                source: entry.source,
                symbol: .arrowTriangleBranch,
                selected: selected,
                open: open,
                subject: info?.subject ?? ReviewSubject(title),
                status: info?.draft == true ? entry.summary.replacingOccurrences(
                    of: "Draft PR · ",
                    with: "",
                ) : entry.summary,
                stale: entry.reasons.contains(where: \.stale),
            )
            Button {
                if showing {
                    expanded.remove(entry.id)
                } else {
                    expanded.insert(entry.id)
                }
            } label: {
                Image(systemSymbol: showing ? .chevronDown : .chevronForward)
                    .font(ReviewFont.caption.weight(.semibold))
                    .foregroundStyle(style.sidebar.metadata)
                    .frame(minWidth: style.mark.actionSize, minHeight: style.mark.actionSize)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("\(showing ? "Hide" : "Show") details for \(entry.source)")
            .help(showing ? "Hide details" : "Show discussions, saved work and reminders")
        }
        .buttonStyle(.plain)
        .listRowBackground(SidebarHighlight(selected: selected))
        .libraryInsets()
    }
}
