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
    @Environment(\.reviewStyle) private var style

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
        Button { open(item) } label: {
            Label {
                InboxItemText(item: item, selected: selected, detailNumber: detailNumber)
            } icon: {
                Image(systemSymbol: symbol)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, detailNumber == nil ? 0 : style.reader.inset)
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(selected ? .isSelected : [])
        }
        .buttonStyle(.plain)
        .foregroundStyle(selected ? style.sidebar.selectedText : Color.primary)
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
            RoundedRectangle(cornerRadius: style.sidebar.radius)
                .fill(style.sidebar.selection)
                .padding(.vertical, style.sidebar.rowInset)
        }
    }
}
