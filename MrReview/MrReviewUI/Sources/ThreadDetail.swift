import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct ThreadDetail: View {
    let reader: DiscussionReader
    let thread: ReviewThread
    @Environment(\.reviewStyle) private var style

    var body: some View {
        DiscussionDock {
            List {
                conversation
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        } composer: {
            if reader.summary != nil, !thread.resolved {
                ReplyPrompt(title: "Reply…") { reader.reply(to: thread) }
                    .disabled(reader.sending || reader.viewedVersion(for: thread) == nil)
                Label("Plan discussion", systemSymbol: .bubbleLeft)
                    .font(ReviewFont.footnote).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var conversation: some View {
        VStack(alignment: .leading) {
            Text(thread.resolved ? "Plan thread · Resolved" : "Plan thread · Open")
                .font(ReviewFont.headline)
            if let original = thread.events.first?.context {
                OriginalPassage(
                    reader: reader,
                    context: original,
                    detached: thread.placement == nil,
                )
            }
        }
        ForEach(thread.events) { event in
            PlanMessage(reader: reader, thread: thread, event: event)
                .padding(.vertical, style.discussion.gap / 3)
        }
        PendingRequests(
            reader: reader,
            id: thread.id,
            latest: thread.latest,
            events: thread.events,
            pending: thread.pending,
            editsNeedReview: thread.editsNeedReview,
        )
        if reader.summary != nil {
            PlanThreadActions(reader: reader, thread: thread)
        }
    }
}

private struct PlanThreadActions: View {
    let reader: DiscussionReader
    let thread: ReviewThread
    @State private var resolving: ReviewThread?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack { actions }
            VStack(alignment: .leading) { actions }
        }
        .buttonStyle(.bordered).buttonBorderShape(.capsule).tint(.primary)
        .disabled(reader.sending)
        .sheet(item: $resolving) { captured in
            ResolveThread(thread: captured) {
                reader.submit(.resolve(threadID: captured.id, expected: captured.latest))
                resolving = nil
            }
        }
        if thread.resolved {
            Text("Request any cancelled work again after reopening.").font(ReviewFont.footnote)
        }
    }

    @ViewBuilder private var actions: some View {
        if thread.resolved {
            Button("Reopen") { reader.submit(.reopen(threadID: thread.id, expected: thread.latest))
            }
        } else {
            Button("Resolve…", systemSymbol: .checkmarkCircle) { resolving = thread }
        }
        Button("Reattach…") { reader.reattach(id: thread.id, latest: thread.latest) }
    }
}

private struct PlanMessage: View {
    let reader: DiscussionReader
    let thread: ReviewThread
    let event: DiscussionEvent

    var body: some View {
        VStack(alignment: .leading) {
            EventText(event: event, promote: promotion)
            EventLinks(reader: reader, event: event)
            if event.isMessage {
                AnswerHistory(reader: reader, threadID: thread.id, messageID: event.id)
            }
        }
        .buttonStyle(.borderless)
    }

    private var promotion: (() -> Void)? {
        guard reader.summary != nil, event.isMessage else { return nil }
        return { promote() }
    }

    private func promote() {
        let original = thread.events.prefix { $0.id != event.id }.compactMap(\.context).last
        let context = event.context ?? original
        reader.compose(DiscussionDraft(
            purpose: .guidance(editing: nil, promotedFrom: event.id),
            anchor: context?.anchor ?? thread.anchor,
            excerpt: context?.excerpt ?? "",
            paragraphAccepted: true,
            body: event.body,
            scope: .target,
        ))
    }
}
