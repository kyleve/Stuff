import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct DiscussionPanel: View {
    @Bindable var reader: DiscussionReader

    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(spacing: 0) {
            DiscussionHeader(title: reader.composer?.form.title ?? "Discussion", back: back) {
                if reader.composer == nil, let selected = reader.selected {
                    PlanDiscussionActions(reader: reader, item: selected)
                        .menuIndicator(.hidden)
                } else if reader.composer == nil {
                    PlanDiscussionMenu(reader: reader)
                        .buttonStyle(DiscussionActionStyle())
                }
            }
            DiscussionStatus(reader: reader)
            NavigationStack {
                content
                    .toolbar(.hidden, for: .navigationBar)
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        DiscussionConnection(reader: reader)
                    }
            }
        }
        .environment(\.conversationFont, style.conversation.message)
        .background(style.deck.surface)
    }

    private var back: (() -> Void)? {
        if reader.composer != nil {
            return { reader.closeEditor() }
        }
        if reader.selected != nil {
            return { reader.selected = nil }
        }
        return nil
    }

    @ViewBuilder private var content: some View {
        if let editor = reader.composer, reader.summary != nil {
            DiscussionForm(reader: reader, editor: editor)
                .id(ObjectIdentifier(editor))
        } else if let item = reader.selected {
            DiscussionDetail(reader: reader, item: item)
                .id(item)
        } else {
            lists
        }
    }

    private var lists: some View {
        Group {
            switch reader.list {
                case .discussions: ThreadList(reader: reader)
                case .guidance: GuidanceList(reader: reader)
                case .batch: BatchList(reader: reader)
                case .drafts: DraftList(reader: reader)
                case .clearance: ClearanceView(reader: reader)
            }
        }
        .safeAreaInset(edge: .top) {
            if reader.choices != nil {
                Button("Show the whole plan") { reader.choices = nil }
                    .buttonStyle(DiscussionActionStyle())
            }
        }
    }
}

private struct PlanDiscussionMenu: View {
    @Bindable var reader: DiscussionReader

    var body: some View {
        Menu {
            Picker("Review list", selection: $reader.list) {
                ForEach(DiscussionReader.ListKind.allCases) { Text($0.rawValue).tag($0) }
            }
        } label: {
            HStack {
                Text(reader.list.rawValue)
                Image(systemSymbol: .chevronDown).font(ReviewFont.caption)
            }
        }
        .menuIndicator(.hidden)
        .accessibilityLabel("Review list")
        .accessibilityValue(reader.list.rawValue)
    }
}

private struct DiscussionConnection: View {
    let reader: DiscussionReader
    @Environment(\.reviewActive) private var active
    @Environment(\.libraryNavigation) private var navigation
    @Environment(\.revealReview) private var revealReview
    @Environment(\.reviewStyle) private var style

    var body: some View {
        // If the plan is beside this card, the reader already shows the notice.
        if active, navigation?.focus == .discussion, revealReview != nil,
           reader.summary != nil, reader.discussion != nil, reader.loadError == nil,
           reader.session.connection.isOffline
        {
            OfflineToast(context: .plan, retry: { await reader.session.refresh() })
                .padding(.bottom, style.floatingCapsule.clearance)
        }
    }
}

private struct DiscussionStatus: View {
    let reader: DiscussionReader
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack {
            if case .interrupted = reader.session.connection, !reader.session.connection.isOffline {
                ConnectionStatus(session: reader.session).font(ReviewFont.footnote)
            }
            if let error = reader.error ?? reader.loadError {
                if reader.error == nil, ReviewSession.isOffline(error) {
                    Text("Reconnect to load this discussion.")
                } else {
                    Text((error as? DiscussionError)?.localizedDescription ?? explanation(error))
                }
                Button("Retry") { reader.error = nil; reader.refresh() }
            }
            if let issue = reader.summary?.discussionIssue {
                Text(issue)
            }
            if let issue = reader.discussion?.issues.first {
                Text("Review unknown. " + issue)
            }
            if let notice = reader.notice {
                Text(notice)
            }
        }
        .font(ReviewFont.footnote)
        .frame(maxWidth: .infinity)
        .background(style.deck.surface)
    }
}
