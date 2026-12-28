import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct InboxItem: View {
    let item: InboxRow
    let open: (InboxRow) -> Void
    let remind: (InboxRow) -> Void
    let cancel: (InboxRow) -> Void
    let blocked: Bool
    var detailNumber: Int?
    @Environment(\.libraryNavigation) private var navigation

    private var selected: Bool {
        detailNumber == nil && navigation?.inboxRowID == InboxEntry.ID(item) && navigation?.path
            .isEmpty == true
    }

    private var symbol: SFSymbol {
        switch item.target {
            case .plan, .passage: .docText
            case .batch: .tray
            case .draft: .pencil
            case .pull: .arrowTriangleBranch
            case .code: .bubbleLeft
            case .bookmark: .bookmark
        }
    }

    var body: some View {
        Group {
            if let detailNumber {
                Button { open(item) } label: {
                    Label {
                        InboxItemText(item: item, detailNumber: detailNumber)
                    } icon: { Image(systemSymbol: symbol) }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .accessibilityElement(children: .combine)
                }
            } else {
                InboxHeading(item: item, symbol: symbol, selected: selected, open: { open(item) })
            }
        }
        .libraryInsets()
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .listRowBackground(SidebarHighlight(selected: selected))
        .contextMenu { reminders }
        .swipeActions(allowsFullSwipe: false) { reminders }
        .accessibilityActions { reminders }
        .help([item.title, item.source, item.reason].joined(separator: "\n"))
    }

    @ViewBuilder private var reminders: some View {
        if [.owner, .ready, .agent, .snoozed].contains(item.section) || item
            .newReviewCreatedAt != nil
        {
            Button(item.due == nil ? "Snooze…" : "Change reminder…", systemSymbol: .clock) {
                remind(item)
            }.disabled(blocked)
            if item.due != nil {
                Button("Bring back now", systemSymbol: .arrowUturnBackward) { cancel(item) }
                    .disabled(blocked)
            }
        }
    }
}

struct SidebarHighlight: View {
    let selected: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        if selected {
            let shape = RoundedRectangle(cornerRadius: style.sidebar.radius)
            shape.fill(style.sidebar.selectionTint)
                .overlay {
                    if style.sidebar.selectionBorder > 0 {
                        shape.strokeBorder(.primary, lineWidth: style.sidebar.selectionBorder)
                    }
                }
                .padding(.horizontal, style.sidebar.highlightInset)
                .padding(.vertical, style.sidebar.rowInset)
        }
    }
}
